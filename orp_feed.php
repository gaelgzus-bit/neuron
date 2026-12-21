<?php
/**
 * EnX OS / Pigeon — src/orp_feed.php
 * Módulo: Feed, Likes, Reports, Gift ActionHash
 * Incluído pelo dispatcher orp0141.php — não acessa diretamente.
 *
 * Variáveis herdadas do dispatcher:
 *   $db, $pdo, $id_pru_str, $dtts_str, $id_friend_str, $action
 *
 * gift_post não cobra e não transfere.
 *   source=buy       → o obj.ah já foi pago em FreeMarket → Inasx
 *   source=inventory → o obj.ah já foi transferido no ActionHash
 * Este módulo só grava a imagepixel pública no post.
 * id_pru_from fica na tabela e não volta no get_feed.
 *
 * get_feed devolve em cada post, além de id_pru_author, o id_pub do autor
 * (id_pub_author, com alias id_pub_autor): é o destino de 12 caracteres que o
 * app precisa para transferir o obj.ah no ActionHash. pru_feed só guarda o
 * id_pru; o id_pub é resolvido por fallback (veja pigeon_attach_author_pub).
 */

if (!defined('PIGEON_FEED_JSON_LOG_ENABLED')) {
    define('PIGEON_FEED_JSON_LOG_ENABLED', true);
}

if (!function_exists('pigeon_log_feed_query_error')) {
    function pigeon_log_feed_query_error(Throwable $error, string $scope): void
    {
        if (!PIGEON_FEED_JSON_LOG_ENABLED) {
            return;
        }

        $path = __DIR__ . '/pigeon-feed-errors.json';
        $handle = @fopen($path, 'c+');
        if ($handle === false) {
            error_log('[PigeonFeed] Could not open JSON diagnostic log.');
            return;
        }

        $locked = false;
        try {
            if (!flock($handle, LOCK_EX)) {
                throw new RuntimeException('Could not lock JSON diagnostic log.');
            }
            $locked = true;
            if (!chmod($path, 0600)) {
                throw new RuntimeException('Could not restrict JSON diagnostic log permissions.');
            }

            rewind($handle);
            $contents = stream_get_contents($handle);
            if ($contents === false) {
                throw new RuntimeException('Could not read JSON diagnostic log.');
            }
            $entries = $contents === '' ? [] : json_decode($contents, true);
            if (!is_array($entries)) {
                error_log('[PigeonFeed] Invalid JSON diagnostic log; starting a new log.');
                $entries = [];
            }

            $entries[] = [
                'timestamp' => gmdate('c'),
                'scope' => $scope,
                'sqlstate' => (string) $error->getCode(),
                'exception' => get_class($error),
                'message' => $error->getMessage(),
            ];
            $json = json_encode(
                array_slice($entries, -100),
                JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE
            );
            if ($json === false || !ftruncate($handle, 0) || !rewind($handle)) {
                throw new RuntimeException('Could not prepare JSON diagnostic log for writing.');
            }

            $length = strlen($json);
            $written = 0;
            while ($written < $length) {
                $bytes = fwrite($handle, substr($json, $written));
                if ($bytes === false || $bytes === 0) {
                    throw new RuntimeException('Could not write JSON diagnostic log.');
                }
                $written += $bytes;
            }
            if (!fflush($handle)) {
                throw new RuntimeException('Could not flush JSON diagnostic log.');
            }
        } catch (Throwable $logError) {
            error_log('[PigeonFeed] JSON diagnostic log failed: ' . $logError->getMessage());
        } finally {
            if ($locked) {
                flock($handle, LOCK_UN);
            }
            fclose($handle);
        }
    }
}

if (!function_exists('otts_incubar')) {
    function otts_incubar(PDO $pdo, string $id_pru_str, string $content, string $prefixo = ''): ?string
    {
        $seedVoucher = null;
        try {
            $pdo->exec("USE enxosksk_tts");
            $res       = $pdo->query("SELECT seed_5 FROM ottshash WHERE seed_5 IS NOT NULL AND seed_5 != '' ORDER BY id DESC LIMIT 1")->fetch(PDO::FETCH_ASSOC);
            $seedAtual = $res['seed_5'] ?? '123456789';
            $seedVoucher = substr($seedAtual, 0, 8);
            $inseed = substr(str_pad(preg_replace('/[^0-9]/', '', $id_pru_str), 12, '0', STR_PAD_LEFT), -12);
            $texto  = $prefixo ? "{$prefixo} {$content}" : $content;
            $pdo->prepare("INSERT INTO ottsseeds_5 (seed, inseed, content, seal) VALUES (:seed, :inseed, :content, 'Collecting')")
                ->execute([':seed' => $seedAtual, ':inseed' => $inseed, ':content' => $texto]);
        } catch (Exception $e) {
            error_log("Erro OttsSeed: " . $e->getMessage());
        } finally {
            if (defined('DB_NAME')) $pdo->exec("USE " . DB_NAME);
        }
        return $seedVoucher;
    }
}

if (!function_exists('pigeon_track_route')) {
    function pigeon_track_route(PDO $pdo, string $fromPru, string $toPru, string $moduleName, string $riskLevel = 'normal'): void
    {
        try {
            $originIp = $_SERVER['HTTP_CF_CONNECTING_IP'] ?? $_SERVER['HTTP_X_FORWARDED_FOR'] ?? $_SERVER['REMOTE_ADDR'] ?? '0.0.0.0';
            if (strpos($originIp, ',') !== false) $originIp = trim(explode(',', $originIp)[0]);
            if (class_exists('OttsVisionAssembly')) $riskLevel = OttsVisionAssembly::evaluate($pdo, $fromPru, $originIp, $moduleName);
            $targetIp = '0.0.0.0'; $originLat = 0.0; $originLon = 0.0; $targetLat = 0.0; $targetLon = 0.0;
            if (class_exists('OttsVisionGeoIpDecoder')) {
                $decoder = new OttsVisionGeoIpDecoder(null, $pdo);
                $geo = $decoder->decode($originIp, $pdo);
                if (!empty($geo['ok'])) { $originLat = $geo['latitude']; $originLon = $geo['longitude']; }
                $t = $pdo->prepare("SELECT ip FROM tts_dles WHERE id_pub = :to ORDER BY id DESC LIMIT 1");
                $t->execute([':to' => $toPru]);
                $tr = $t->fetch(PDO::FETCH_ASSOC);
                if ($tr && !empty($tr['ip'])) {
                    $targetIp = $tr['ip'];
                    $gT = $decoder->decode($targetIp, $pdo);
                    if (!empty($gT['ok'])) { $targetLat = $gT['latitude']; $targetLon = $gT['longitude']; }
                }
            }
            $pdo->prepare("INSERT INTO otts_pigeon_routes (id_pru_from,origin_ip,origin_lat,origin_lon,id_pru_to,target_ip,target_lat,target_lon,module_name,risk_level,created_at) VALUES (:fp,:oi,:ol,:oln,:tp,:ti,:tl,:tln,:m,:r,NOW())")
                ->execute([':fp'=>$fromPru,':oi'=>$originIp,':ol'=>$originLat,':oln'=>$originLon,':tp'=>$toPru,':ti'=>$targetIp,':tl'=>$targetLat,':tln'=>$targetLon,':m'=>$moduleName,':r'=>$riskLevel]);
        } catch (Throwable $e) { error_log('[OttsVision] ' . $e->getMessage()); }
    }
}

if (!function_exists('pigeon_feed_gifts_ready')) {
    function pigeon_feed_gifts_ready(PDO $pdo): void
    {
        $pdo->exec(
            "CREATE TABLE IF NOT EXISTS pru_feed_gifts (
                id INT NOT NULL AUTO_INCREMENT,
                id_post INT NOT NULL,
                image_pixel VARCHAR(10000) NOT NULL,
                idaction VARCHAR(16) DEFAULT NULL,
                source ENUM('buy','inventory') NOT NULL DEFAULT 'inventory',
                id_pru_from VARCHAR(32) NOT NULL,
                created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
                PRIMARY KEY (id),
                UNIQUE KEY uniq_idaction (idaction),
                KEY idx_post (id_post)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
        );
    }
}

if (!function_exists('pigeon_attach_gifts')) {
    function pigeon_attach_gifts(PDO $pdo, array $posts): array
    {
        if (empty($posts)) return $posts;
        $ids = [];
        foreach ($posts as $post) {
            $ids[] = (int)($post['post_id'] ?? 0);
        }
        $ids = array_values(array_filter($ids));
        $byPost = [];
        if (!empty($ids)) {
            $in = implode(',', $ids);
            $rows = $pdo->query(
                "SELECT id, id_post, image_pixel, idaction
                 FROM pru_feed_gifts
                 WHERE id_post IN ($in)
                 ORDER BY id ASC"
            )->fetchAll(PDO::FETCH_ASSOC);
            foreach ($rows as $row) {
                $byPost[(int)$row['id_post']][] = [
                    'id' => (int)$row['id'],
                    'idaction' => $row['idaction'],
                    'image_pixel' => $row['image_pixel'],
                ];
            }
        }
        foreach ($posts as &$post) {
            $postId = (int)($post['post_id'] ?? 0);
            $post['gifts'] = $byPost[$postId] ?? [];
        }
        unset($post);
        return $posts;
    }
}

if (!function_exists('pigeon_table_has_column')) {
    /** A coluna existe? (cache por requisição; falha de consulta = false) */
    function pigeon_table_has_column(PDO $pdo, string $table, string $column): bool
    {
        static $cache = [];
        $key = $table . '.' . $column;
        if (isset($cache[$key])) {
            return $cache[$key];
        }
        try {
            $stmt = $pdo->prepare(
                "SELECT COUNT(*) FROM information_schema.COLUMNS
                 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :t AND COLUMN_NAME = :c"
            );
            $stmt->execute([':t' => $table, ':c' => $column]);
            return $cache[$key] = ((int) $stmt->fetchColumn() > 0);
        } catch (Throwable $e) {
            return $cache[$key] = false;
        }
    }
}

if (!function_exists('pigeon_ensure_feed_scope_column')) {
    function pigeon_ensure_feed_scope_column(PDO $pdo): bool
    {
        $columnExists = static function () use ($pdo): bool {
            $stmt = $pdo->prepare(
                "SELECT COUNT(*) FROM information_schema.COLUMNS
                 WHERE TABLE_SCHEMA = DATABASE()
                   AND TABLE_NAME = 'pru_nnm'
                   AND COLUMN_NAME = 'feed_scope'"
            );
            $stmt->execute();
            return (int)$stmt->fetchColumn() > 0;
        };
        try {
            if ($columnExists()) {
                return true;
            }
        } catch (Throwable $e) {
            error_log('[PigeonFeedScope] Could not inspect pru_nnm.feed_scope: ' . $e->getMessage());
            return false;
        }
        try {
            $pdo->exec(
                "ALTER TABLE pru_nnm
                 ADD COLUMN feed_scope ENUM('contacts','global')
                 NOT NULL DEFAULT 'contacts'"
            );
        } catch (Throwable $e) {
            error_log('[PigeonFeedScope] Could not add pru_nnm.feed_scope: ' . $e->getMessage());
        }
        try {
            return $columnExists();
        } catch (Throwable $e) {
            error_log('[PigeonFeedScope] Could not verify pru_nnm.feed_scope: ' . $e->getMessage());
            return false;
        }
    }
}

if (!function_exists('pigeon_get_feed_scope')) {
    function pigeon_get_feed_scope(PDO $pdo, string $idPru): string
    {
        if (!pigeon_ensure_feed_scope_column($pdo)) {
            return 'contacts';
        }
        try {
            $stmt = $pdo->prepare(
                'SELECT feed_scope FROM pru_nnm
                 WHERE TRIM(id_pru) = TRIM(:id_pru) LIMIT 1'
            );
            $stmt->execute([':id_pru' => $idPru]);
            $scope = $stmt->fetchColumn();
            return in_array($scope, ['contacts', 'global'], true)
                ? $scope
                : 'contacts';
        } catch (Throwable $e) {
            error_log('[PigeonFeedScope] Could not read feed scope: ' . $e->getMessage());
            return 'contacts';
        }
    }
}

if (!function_exists('pigeon_set_feed_scope')) {
    function pigeon_set_feed_scope(PDO $pdo, string $idPru, string $scope, ?string $idPub = null): bool
    {
        $scope = strtolower(trim($scope));
        if (!in_array($scope, ['contacts', 'global'], true)) {
            return false;
        }
        if (!pigeon_ensure_feed_scope_column($pdo)) {
            return false;
        }
        $stmt = $pdo->prepare(
            'INSERT INTO pru_nnm (id_pru, id_pub, feed_scope)
             VALUES (:id_pru, :id_pub, :insert_scope)
             ON DUPLICATE KEY UPDATE feed_scope = :update_scope'
        );
        return $stmt->execute([
            ':id_pru' => $idPru,
            ':id_pub' => $idPub ?? $idPru,
            ':insert_scope' => $scope,
            ':update_scope' => $scope,
        ]);
    }
}

if (!function_exists('pigeon_attach_author_pub')) {
    /**
     * pru_feed só tem id_pru_author. O app precisa do id_pub do autor (12
     * caracteres) para presentear/transferir o obj.ah. Resolve por fallback, na
     * ordem, e só consulta quem ainda não foi resolvido:
     *   1) pru_nnm.id_pub        (se a coluna existir)
     *   2) enx_nation.id_pub     via enx_nation.id_pru (se a coluna existir)
     *   3) enx_nation.id_pub     quando o próprio id_pru já é um id_pub
     *   4) o id_pru, se tiver 12 caracteres (mesma convenção do pigeon_track_route)
     * Cada post ganha id_pub_author (+ alias id_pub_autor) e id_pub_source, que
     * diz qual fallback respondeu ('' = não resolvido).
     */
    function pigeon_attach_author_pub(PDO $pdo, array $posts): array
    {
        if (empty($posts)) return $posts;

        $authors = [];
        foreach ($posts as $post) {
            $a = trim((string) ($post['id_pru_author'] ?? ''));
            if ($a !== '') $authors[$a] = true;
        }
        $authors = array_map('strval', array_keys($authors)); // chave numérica vira int
        if (empty($authors)) return $posts;

        $map = [];    // id_pru => id_pub
        $source = []; // id_pru => origem

        $lookup = static function (string $label, string $sqlTpl) use ($pdo, $authors, &$map, &$source): void {
            $pending = array_values(array_filter($authors, static fn($a) => !isset($map[$a])));
            if (empty($pending)) return;
            foreach (array_chunk($pending, 200) as $chunk) {
                $in = implode(',', array_fill(0, count($chunk), '?'));
                try {
                    $stmt = $pdo->prepare(str_replace('{IN}', $in, $sqlTpl));
                    $stmt->execute($chunk);
                    while ($r = $stmt->fetch(PDO::FETCH_ASSOC)) {
                        $k = (string) $r['k'];
                        $v = trim((string) $r['v']);
                        if ($v !== '' && !isset($map[$k])) {
                            $map[$k] = $v;
                            $source[$k] = $label;
                        }
                    }
                } catch (Throwable $e) {
                    error_log('[PigeonAuthor] ' . $label . ': ' . $e->getMessage());
                }
            }
        };

        if (pigeon_table_has_column($pdo, 'pru_nnm', 'id_pub')) {
            $lookup('pru_nnm',
                "SELECT TRIM(id_pru) AS k, TRIM(id_pub) AS v FROM pru_nnm
                 WHERE TRIM(id_pru) IN ({IN}) AND id_pub IS NOT NULL AND TRIM(id_pub) <> ''");
        }
        if (pigeon_table_has_column($pdo, 'enx_nation', 'id_pru')) {
            $lookup('enx_nation',
                "SELECT TRIM(id_pru) AS k, TRIM(id_pub) AS v FROM enx_nation
                 WHERE TRIM(id_pru) IN ({IN}) AND id_pub IS NOT NULL AND TRIM(id_pub) <> ''");
        }
        $lookup('enx_nation_pub',
            "SELECT TRIM(id_pub) AS k, TRIM(id_pub) AS v FROM enx_nation
             WHERE TRIM(id_pub) IN ({IN})");

        foreach ($authors as $a) {
            if (!isset($map[$a]) && strlen($a) === 12) {
                $map[$a] = $a;
                $source[$a] = 'id_pru';
            }
        }

        foreach ($posts as &$post) {
            $a = trim((string) ($post['id_pru_author'] ?? ''));
            $pub = $map[$a] ?? '';
            $post['id_pub_author'] = $pub;
            $post['id_pub_autor']  = $pub; // alias (grafia que o app pode estar lendo)
            $post['id_pub_source'] = $source[$a] ?? '';
        }
        unset($post);
        return $posts;
    }
}

switch ($action) {

    case 'set_feed_scope':
        $decodedInput = json_decode(file_get_contents('php://input'), true);
        $requestedScope = is_array($decodedInput)
            ? trim((string)($decodedInput['scope'] ?? ''))
            : trim((string)($_REQUEST['scope'] ?? ''));
        if (!in_array($requestedScope, ['contacts', 'global'], true)) {
            echo json_encode([
                'status' => 'error',
                'code' => 'PRU_400',
                'message' => 'Scope inválido. Use contacts ou global.',
            ]);
            break;
        }
        try {
            if (!pigeon_set_feed_scope($pdo, $id_pru_str, $requestedScope, $id_pub_str)) {
                echo json_encode([
                    'status' => 'error',
                    'code' => 'PRU_500',
                    'message' => 'Não foi possível salvar a preferência do feed.',
                ]);
                break;
            }
            echo json_encode([
                'status' => 'success',
                'action' => 'set_feed_scope',
                'feed_scope' => $requestedScope,
            ]);
        } catch (Throwable $e) {
            error_log('[PigeonFeedScope] Could not save feed scope: ' . $e->getMessage());
            echo json_encode([
                'status' => 'error',
                'code' => 'PRU_500',
                'message' => 'Não foi possível salvar a preferência do feed.',
            ]);
        }
        break;

    case 'get_feed':
        $feedScope = pigeon_get_feed_scope($pdo, $id_pru_str);
        $scope = $feedScope;
        $isGlobalFeed = $scope === 'global';
        $hasContactRelation =
            pigeon_table_has_column($pdo, 'pru_tact', 'id_pru')
            && pigeon_table_has_column($pdo, 'pru_tact', 'id_friend');
        $nationNameJoin = '';
        $contactJoin = '';
        $nameFallback = 'f.id_pru_author';
        if (
            !$isGlobalFeed
            && $hasContactRelation
            && pigeon_table_has_column($pdo, 'pru_tact', 'name_friend')
        ) {
            $contactJoin = 'LEFT JOIN pru_tact t
                            ON TRIM(t.id_pru) = TRIM(:my_id_tact)
                           AND TRIM(t.id_friend) COLLATE utf8mb4_unicode_ci
                               = TRIM(f.id_pru_author) COLLATE utf8mb4_unicode_ci';
            $nameFallback = "COALESCE(NULLIF(TRIM(t.name_friend), ''), f.id_pru_author)";
        }
        $nationNameExpr = $nameFallback;
        if (
            pigeon_table_has_column($pdo, 'enx_nation', 'id_pru')
            && pigeon_table_has_column($pdo, 'enx_nation', 'name')
        ) {
            $nationNameJoin = "LEFT JOIN enx_nation nation
                               ON TRIM(nation.id_pru) COLLATE utf8mb4_unicode_ci
                                  = TRIM(f.id_pru_author) COLLATE utf8mb4_unicode_ci";
            $nationNameExpr = "COALESCE(NULLIF(TRIM(nation.name), ''), $nameFallback)";
        }
        $feedFilter = $isGlobalFeed
            ? "(f.id_pru_author COLLATE utf8mb4_unicode_ci = :my_id_filter
                OR COALESCE((
                    SELECT author_scope.feed_scope
                    FROM pru_nnm author_scope
                    WHERE TRIM(author_scope.id_pru) COLLATE utf8mb4_unicode_ci
                        = TRIM(f.id_pru_author) COLLATE utf8mb4_unicode_ci
                    LIMIT 1
                ), 'contacts') = 'global'"
                . ($hasContactRelation
                    ? ' OR f.id_pru_author COLLATE utf8mb4_unicode_ci IN (
                        SELECT id_friend COLLATE utf8mb4_unicode_ci
                        FROM pru_tact WHERE id_pru = :my_id_sub
                    )'
                    : '')
                . ')'
            : ($hasContactRelation
                ? '(f.id_pru_author COLLATE utf8mb4_unicode_ci = :my_id_filter
                    OR f.id_pru_author COLLATE utf8mb4_unicode_ci IN (
                        SELECT id_friend COLLATE utf8mb4_unicode_ci
                        FROM pru_tact WHERE id_pru = :my_id_sub
                    ))'
                : 'f.id_pru_author = :my_id_filter');
        $profilePhotoExpr = pigeon_table_has_column($pdo, 'pru_nnm', 'prof_photo')
            ? "COALESCE(n.prof_photo, '')"
            : "''";
        $profileVerifiedExpr = pigeon_table_has_column($pdo, 'pru_nnm', 'prof_verified')
            ? 'COALESCE(n.prof_verified, 0)'
            : '0';
        $profileJoin = ($profilePhotoExpr !== "''" || $profileVerifiedExpr !== '0')
            ? 'LEFT JOIN pru_nnm n
               ON TRIM(n.id_pru) COLLATE utf8mb4_unicode_ci
                  = TRIM(f.id_pru_author) COLLATE utf8mb4_unicode_ci'
            : '';
        $mediaUrlExpr = pigeon_table_has_column($pdo, 'pru_feed', 'media_url')
            ? 'f.media_url'
            : 'NULL';
        $mediaTypeExpr = pigeon_table_has_column($pdo, 'pru_feed', 'media_type')
            ? 'f.media_type'
            : 'NULL';
        $likesExpr = pigeon_table_has_column($pdo, 'pru_feed', 'likes_count')
            ? 'f.likes_count'
            : '0';
        $likedByMeExpr = pigeon_table_has_column($pdo, 'pru_feed_likes', 'id_post')
            && pigeon_table_has_column($pdo, 'pru_feed_likes', 'id_pru_liker')
            ? "(SELECT COUNT(*) FROM pru_feed_likes fl WHERE fl.id_post = f.id AND fl.id_pru_liker = :my_id_like)"
            : '0';
        try {
            $feedStmt = $pdo->prepare(
            "SELECT f.id AS post_id, f.id_pru_author, f.content, $mediaUrlExpr AS media_url, $mediaTypeExpr AS media_type, $likesExpr AS likes_count, f.created_at,
                    $nationNameExpr AS author_name,
                    $profileVerifiedExpr AS prof_verified,
                    $profilePhotoExpr AS prof_photo,
                    $likedByMeExpr AS liked_by_me
             FROM pru_feed f
             $contactJoin
             $profileJoin
             $nationNameJoin
             WHERE $feedFilter
             ORDER BY f.created_at DESC LIMIT 50"
            );
            $feedParams = [];
            if ($likedByMeExpr !== '0') {
                $feedParams[':my_id_like'] = $id_pru_str;
            }
            if ($contactJoin !== '') {
                $feedParams[':my_id_tact'] = $id_pru_str;
            }
            $feedParams[':my_id_filter'] = $id_pru_str;
            if ($hasContactRelation) {
                $feedParams[':my_id_sub'] = $id_pru_str;
            }
            $feedStmt->execute($feedParams);
            $posts = $feedStmt->fetchAll(PDO::FETCH_ASSOC);
        } catch (Throwable $e) {
            error_log('[PigeonFeed] get_feed query failed: ' . $e->getMessage());
            pigeon_log_feed_query_error($e, $scope);
            echo json_encode([
                'status' => 'error',
                'code' => 'PRU_500',
                'message' => 'Não foi possível consultar as publicações.',
            ]);
            break;
        }
        try {
            $availableFeedRows = (int)$pdo->query('SELECT COUNT(*) FROM pru_feed')->fetchColumn();
        } catch (Throwable $e) {
            $availableFeedRows = -1;
            error_log('[PigeonFeed] get_feed count failed: ' . $e->getMessage());
        }
        error_log(
            '[PigeonFeed] get_feed scope=' . $scope
            . ' available=' . $availableFeedRows
            . ' returned=' . count($posts)
        );
        try {
            $posts = pigeon_attach_author_pub($pdo, $posts);
        } catch (Throwable $e) {
            // Não derruba o feed: sem id_pub_author o app só não consegue presentear.
            error_log('[PigeonAuthor] get_feed: ' . $e->getMessage());
        }
        try {
            pigeon_feed_gifts_ready($pdo);
            $posts = pigeon_attach_gifts($pdo, $posts);
        } catch (Throwable $e) {
            error_log('[PigeonGift] get_feed: ' . $e->getMessage());
            foreach ($posts as &$post) {
                if (!isset($post['gifts'])) $post['gifts'] = [];
            }
            unset($post);
        }
        $ownerName = '';
        if (
            pigeon_table_has_column($pdo, 'enx_nation', 'id_pru')
            && pigeon_table_has_column($pdo, 'enx_nation', 'name')
        ) {
            $nameQuery = $pdo->prepare(
                "SELECT TRIM(name) FROM enx_nation
                 WHERE TRIM(id_pru) = TRIM(:id_pru) LIMIT 1"
            );
            $nameQuery->execute([':id_pru' => $id_pru_str]);
            $ownerName = trim((string)$nameQuery->fetchColumn());
        }
        echo json_encode([
            'status' => 'success',
            'action' => 'get_feed',
            'owner_name' => $ownerName,
            'scope' => $scope,
            'feed_scope' => $feedScope,
            'total' => count($posts),
            'data' => $posts,
        ]);
        break;

    case 'create_post':
        $jsonInput   = json_decode(file_get_contents('php://input'), true);
        $content     = isset($jsonInput['content']) ? trim($jsonInput['content']) : '';
        $imageBase64 = $jsonInput['image'] ?? null;

        if (empty($content) && empty($imageBase64)) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'Conteudo ou imagem da postagem ausentes.']); exit;
        }

        $mediaUrl = null; $mediaType = null;
        if (!empty($imageBase64) && preg_match('/^data:image\/(\w+);base64,/', $imageBase64, $type)) {
            $data = base64_decode(substr($imageBase64, strpos($imageBase64, ',') + 1));
            if ($data !== false) {
                $ext  = strtolower($type[1]);
                $nome = 'feed_' . $id_pru_str . '_' . time() . '.' . $ext;
                $dir  = __DIR__ . '/../assets/global/';
                if (!is_dir($dir)) mkdir($dir, 0755, true);
                if (file_put_contents($dir . $nome, $data)) { $mediaUrl = '/assets/global/' . $nome; $mediaType = 'image/' . $ext; }
            }
        }

        try {
            $stmt = $pdo->prepare("INSERT INTO pru_feed (id_pru_author, content, media_url, media_type, created_at) VALUES (:author, :content, :media_url, :media_type, NOW())");
            if ($stmt->execute([':author' => $id_pru_str, ':content' => $content, ':media_url' => $mediaUrl, ':media_type' => $mediaType])) {
                $idPost = $pdo->lastInsertId();
                pigeon_track_route($pdo, $id_pru_str, $id_pru_str, 'Feed Post', 'normal');
                otts_incubar($pdo, $id_pru_str, !empty($content) ? $content : 'Mídia: ' . $mediaType, 'ps');
                echo json_encode(['status' => 'success', 'action' => 'create_post', 'post_id' => $idPost]);
            } else {
                echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao criar postagem.']);
            }
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    case 'edit_post':
        $jsonInput = json_decode(file_get_contents('php://input'), true);
        $id_post   = isset($jsonInput['id_post']) ? (int)$jsonInput['id_post'] : null;
        $content   = isset($jsonInput['content']) ? trim($jsonInput['content']) : '';
        if (!$id_post || empty($content)) { echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'ID da postagem ou novo conteudo ausente.']); exit; }
        try {
            $check = $db->select("SELECT id_pru_author FROM pru_feed WHERE id = :post", [':post' => $id_post]);
            if (empty($check) || $check[0]['id_pru_author'] !== $id_pru_str) { echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Permissao negada.']); exit; }
            $ok = $pdo->prepare("UPDATE pru_feed SET content = :content WHERE id = :post AND id_pru_author = :author")
                       ->execute([':content' => $content, ':post' => $id_post, ':author' => $id_pru_str]);
            echo json_encode($ok ? ['status' => 'success', 'action' => 'edit_post'] : ['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao atualizar postagem.']);
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    case 'delete_post':
        $jsonInput = json_decode(file_get_contents('php://input'), true);
        $id_post   = isset($jsonInput['id_post']) ? (int)$jsonInput['id_post'] : null;
        if (!$id_post) { echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'ID da postagem ausente.']); exit; }
        try {
            $post = $db->select("SELECT id_pru_author, media_url FROM pru_feed WHERE id = :post", [':post' => $id_post]);
            if (empty($post) || $post[0]['id_pru_author'] !== $id_pru_str) { echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Permissao negada.']); exit; }
            if (!empty($post[0]['media_url'])) @unlink($_SERVER['DOCUMENT_ROOT'] . $post[0]['media_url']);
            $pdo->prepare("DELETE FROM pru_feed_likes   WHERE id_post = :post")->execute([':post' => $id_post]);
            $pdo->prepare("DELETE FROM pru_feed_reports WHERE id_post = :post")->execute([':post' => $id_post]);
            try {
                pigeon_feed_gifts_ready($pdo);
                $pdo->prepare("DELETE FROM pru_feed_gifts WHERE id_post = :post")->execute([':post' => $id_post]);
            } catch (Throwable $e) {
                error_log('[PigeonGift] delete: ' . $e->getMessage());
            }
            $ok = $pdo->prepare("DELETE FROM pru_feed WHERE id = :post AND id_pru_author = :author")->execute([':post' => $id_post, ':author' => $id_pru_str]);
            echo json_encode($ok ? ['status' => 'success', 'action' => 'delete_post'] : ['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao apagar postagem.']);
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    case 'report_post':
        $jsonInput = json_decode(file_get_contents('php://input'), true);
        $id_post   = isset($jsonInput['id_post']) ? (int)$jsonInput['id_post'] : null;
        $reason    = isset($jsonInput['reason']) ? trim($jsonInput['reason']) : 'Conteudo inadequado';
        if (!$id_post) { echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'ID da postagem ausente.']); exit; }
        try {
            $post = $db->select("SELECT id FROM pru_feed WHERE id = :post", [':post' => $id_post]);
            if (empty($post)) { echo json_encode(['status' => 'error', 'code' => 'PRU_404', 'message' => 'Postagem nao encontrada.']); exit; }
            $ok = $pdo->prepare("INSERT INTO pru_feed_reports (id_post, id_pru_reporter, reason, created_at) VALUES (:post, :reporter, :reason, NOW())")
                       ->execute([':post' => $id_post, ':reporter' => $id_pru_str, ':reason' => $reason]);
            echo json_encode($ok ? ['status' => 'success', 'action' => 'report_post', 'message' => 'Denuncia registrada.'] : ['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao registrar denuncia.']);
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    case 'toggle_like':
        $jsonInput = json_decode(file_get_contents('php://input'), true);
        $id_post   = isset($jsonInput['id_post']) ? (int)$jsonInput['id_post'] : null;
        if (!$id_post) { echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'ID da postagem ausente.']); exit; }
        try {
            $check = $db->select("SELECT id FROM pru_feed_likes WHERE id_post = :post AND id_pru_liker = :liker", [':post' => $id_post, ':liker' => $id_pru_str]);
            if (!empty($check)) {
                $pdo->prepare("DELETE FROM pru_feed_likes WHERE id_post = :post AND id_pru_liker = :liker")->execute([':post' => $id_post, ':liker' => $id_pru_str]);
                $pdo->prepare("UPDATE pru_feed SET likes_count = GREATEST(likes_count - 1, 0) WHERE id = :post")->execute([':post' => $id_post]);
                echo json_encode(['status' => 'success', 'action' => 'unliked']);
            } else {
                $pdo->prepare("INSERT INTO pru_feed_likes (id_post, id_pru_liker, created_at) VALUES (:post, :liker, NOW())")->execute([':post' => $id_post, ':liker' => $id_pru_str]);
                $pdo->prepare("UPDATE pru_feed SET likes_count = likes_count + 1 WHERE id = :post")->execute([':post' => $id_post]);
                echo json_encode(['status' => 'success', 'action' => 'liked']);
            }
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    // Selo público. Pagamento e transferência acontecem antes, fora daqui.
    case 'gift_post':
        $jsonInput = json_decode(file_get_contents('php://input'), true);
        $id_post   = isset($jsonInput['id_post']) ? (int)$jsonInput['id_post'] : 0;
        $pixel     = isset($jsonInput['image_pixel']) ? trim($jsonInput['image_pixel']) : '';
        $source    = (isset($jsonInput['source']) && $jsonInput['source'] === 'buy') ? 'buy' : 'inventory';
        $idaction  = isset($jsonInput['idaction']) ? preg_replace('/[^A-Za-z0-9]/', '', $jsonInput['idaction']) : '';
        if (!$id_post || $pixel === '') {
            echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'Post ou imagepixel ausente.']);
            exit;
        }
        if (strlen($pixel) > 10000) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'Imagepixel acima de 10000.']);
            exit;
        }
        try {
            $visible = $db->select(
                "SELECT f.id, f.id_pru_author
                 FROM pru_feed f
                 WHERE f.id = :post
                   AND (
                        f.id_pru_author = :me
                        OR f.id_pru_author IN (SELECT id_friend FROM pru_tact WHERE id_pru = :me2)
                   )",
                [':post' => $id_post, ':me' => $id_pru_str, ':me2' => $id_pru_str]
            );
            if (empty($visible)) {
                echo json_encode(['status' => 'error', 'code' => 'PRU_404', 'message' => 'Postagem nao encontrada.']);
                exit;
            }
            pigeon_feed_gifts_ready($pdo);
            $author = $visible[0]['id_pru_author'];
            $stmt = $pdo->prepare(
                "INSERT INTO pru_feed_gifts
                    (id_post, image_pixel, idaction, source, id_pru_from)
                 VALUES
                    (:post, :pixel, :idaction, :source, :from_pru)"
            );
            $ok = $stmt->execute([
                ':post' => $id_post,
                ':pixel' => $pixel,
                ':idaction' => $idaction === '' ? null : $idaction,
                ':source' => $source,
                ':from_pru' => $id_pru_str,
            ]);
            if (!$ok) {
                echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao selar o presente.']);
                exit;
            }
            pigeon_track_route(
                $pdo,
                $id_pru_str,
                $author,
                $source === 'buy' ? 'Gift FreeMarket' : 'Gift ActionHash',
                'normal'
            );
            $count = (int)$pdo->query("SELECT COUNT(*) FROM pru_feed_gifts WHERE id_post = " . (int)$id_post)->fetchColumn();
            echo json_encode([
                'status' => 'success',
                'action' => 'gift_post',
                'source' => $source,
                'gift_id' => (int)$pdo->lastInsertId(),
                'gift_count' => $count,
            ]);
        } catch (PDOException $e) {
            $duplicate = $e->getCode() === '23000' || strpos($e->getMessage(), 'Duplicate') !== false;
            echo json_encode([
                'status' => 'error',
                'code' => $duplicate ? 'PRU_409' : 'PRU_500',
                'message' => $duplicate ? 'Este obj.ah ja foi presenteado.' : 'Erro PDO: ' . $e->getMessage(),
            ]);
        }
        break;
}
