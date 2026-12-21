<?php
/**
 * EnX OS / Pigeon — src/orp_mail.php
 * Módulo: Contatos, Mensagens, Perfil, Status, PTT
 * Incluído pelo dispatcher orp0141.php — não acessa diretamente.
 *
 * Variáveis herdadas do dispatcher:
 *   $db, $pdo, $id_pru_str, $dtts_str, $id_friend_str, $action
 */

// ── Função de rastreamento OttsVision NOC ─────────────────────────────────────
function pigeon_track_route(PDO $pdo, string $fromPru, string $toPru, string $moduleName, string $riskLevel = 'normal'): void
{
    try {
        $originIp = $_SERVER['HTTP_CF_CONNECTING_IP']
            ?? $_SERVER['HTTP_X_FORWARDED_FOR']
            ?? $_SERVER['REMOTE_ADDR']
            ?? '0.0.0.0';

        if (strpos($originIp, ',') !== false) {
            $originIp = trim(explode(',', $originIp)[0]);
        }

        if (class_exists('OttsVisionAssembly')) {
            $riskLevel = OttsVisionAssembly::evaluate($pdo, $fromPru, $originIp, $moduleName);
        }

        $targetIp  = '0.0.0.0';
        $originLat = 0.0; $originLon = 0.0;
        $targetLat = 0.0; $targetLon = 0.0;

        if (class_exists('OttsVisionGeoIpDecoder')) {
            $decoder   = new OttsVisionGeoIpDecoder(null, $pdo);
            $geoOrigin = $decoder->decode($originIp, $pdo);
            if (!empty($geoOrigin['ok'])) { $originLat = $geoOrigin['latitude']; $originLon = $geoOrigin['longitude']; }

            $stmtT = $pdo->prepare("SELECT ip FROM tts_dles WHERE id_pub = :to ORDER BY id DESC LIMIT 1");
            $stmtT->execute([':to' => $toPru]);
            $targetRow = $stmtT->fetch(PDO::FETCH_ASSOC);
            if ($targetRow && !empty($targetRow['ip'])) {
                $targetIp  = $targetRow['ip'];
                $geoTarget = $decoder->decode($targetIp, $pdo);
                if (!empty($geoTarget['ok'])) { $targetLat = $geoTarget['latitude']; $targetLon = $geoTarget['longitude']; }
            }
        }

        $pdo->prepare(
            "INSERT INTO otts_pigeon_routes
             (id_pru_from, origin_ip, origin_lat, origin_lon, id_pru_to, target_ip, target_lat, target_lon, module_name, risk_level, created_at)
             VALUES (:from_pru, :origin_ip, :origin_lat, :origin_lon, :to_pru, :target_ip, :target_lat, :target_lon, :module, :risk, NOW())"
        )->execute([
            ':from_pru' => $fromPru, ':origin_ip' => $originIp, ':origin_lat' => $originLat, ':origin_lon' => $originLon,
            ':to_pru'   => $toPru,   ':target_ip' => $targetIp, ':target_lat' => $targetLat, ':target_lon' => $targetLon,
            ':module'   => $moduleName, ':risk' => $riskLevel
        ]);
    } catch (Throwable $e) {
        error_log('[OttsVision Pigeon Route Error] ' . $e->getMessage());
    }
}

// ── Helper OttsSeed ───────────────────────────────────────────────────────────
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

function pigeon_profile_public_name(PDO $pdo, string $idPru): string
{
    static $canLookup = null;
    if ($canLookup === null) {
        $check = $pdo->prepare(
            "SELECT COUNT(*) FROM information_schema.COLUMNS
             WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'enx_nation'
               AND COLUMN_NAME IN ('id_pru', 'name')"
        );
        $check->execute();
        $canLookup = (int)$check->fetchColumn() === 2;
    }
    if (!$canLookup) return '';

    $stmt = $pdo->prepare(
        "SELECT TRIM(name) FROM enx_nation
         WHERE TRIM(id_pru) = TRIM(:id_pru) LIMIT 1"
    );
    $stmt->execute([':id_pru' => $idPru]);
    $name = trim((string)$stmt->fetchColumn());
    return $name === '' ? '' : $name;
}

function pigeon_profile_badges_schema(PDO $pdo): void
{
    $pdo->exec(
        "CREATE TABLE IF NOT EXISTS pru_profile_badges (
            id_pub VARCHAR(32) NOT NULL,
            position SMALLINT UNSIGNED NOT NULL,
            image_pixel VARCHAR(10000) NOT NULL,
            image_pixel_hash CHAR(64) NOT NULL DEFAULT '',
            description VARCHAR(255) NOT NULL DEFAULT '',
            PRIMARY KEY (id_pub, position),
            UNIQUE KEY uniq_profile_badge_public_pixel (id_pub, image_pixel_hash)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
    );
    $columns = $pdo->query(
        "SELECT COLUMN_NAME FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pru_profile_badges'"
    )->fetchAll(PDO::FETCH_COLUMN);
    if (!in_array('id_pub', $columns, true)) {
        if (!in_array('id_pru', $columns, true)) {
            throw new RuntimeException(
                'pru_profile_badges precisa de id_pub ou id_pru para migração.'
            );
        }
        $pdo->exec(
            "ALTER TABLE pru_profile_badges
             ADD COLUMN id_pub VARCHAR(32) NOT NULL DEFAULT '' FIRST"
        );
        $columns[] = 'id_pub';
    }
    if (!in_array('image_pixel_hash', $columns, true)) {
        $pdo->exec(
            "ALTER TABLE pru_profile_badges
             ADD COLUMN image_pixel_hash CHAR(64) NOT NULL DEFAULT '' AFTER image_pixel"
        );
    }
    if (in_array('id_pru', $columns, true)) {
        $pdo->exec(
            "UPDATE pru_profile_badges b
             LEFT JOIN pru_nnm n ON TRIM(n.id_pru) = TRIM(b.id_pru)
             SET b.id_pub = COALESCE(NULLIF(TRIM(n.id_pub), ''), TRIM(b.id_pru))
             WHERE b.id_pub = ''"
        );
    }
    $pdo->exec(
        "UPDATE pru_profile_badges
         SET image_pixel_hash = SHA2(LOWER(TRIM(image_pixel)), 256)
         WHERE image_pixel_hash = ''"
    );
    $indexes = $pdo->query(
        "SELECT INDEX_NAME FROM information_schema.STATISTICS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pru_profile_badges'"
    )->fetchAll(PDO::FETCH_COLUMN);
    if (!in_array('uniq_profile_badge_public_pixel', $indexes, true)) {
        $pdo->exec(
            "DELETE older FROM pru_profile_badges older
             INNER JOIN pru_profile_badges newer
                 ON older.id_pub = newer.id_pub
                AND older.image_pixel_hash = newer.image_pixel_hash
                AND older.position > newer.position"
        );
        try {
            $pdo->exec(
                "ALTER TABLE pru_profile_badges
                 ADD UNIQUE KEY uniq_profile_badge_public_pixel (id_pub, image_pixel_hash)"
            );
        } catch (Throwable $e) {
            $indexCheck = $pdo->prepare(
                "SELECT COUNT(*) FROM information_schema.STATISTICS
                 WHERE TABLE_SCHEMA = DATABASE()
                   AND TABLE_NAME = 'pru_profile_badges'
                   AND INDEX_NAME = 'uniq_profile_badge_public_pixel'"
            );
            $indexCheck->execute();
            if ((int)$indexCheck->fetchColumn() === 0) throw $e;
        }
    }
    $pdo->exec(
        "CREATE TABLE IF NOT EXISTS pru_profile_settings (
            id_pru VARCHAR(32) NOT NULL,
            show_badges TINYINT(1) NOT NULL DEFAULT 1,
            PRIMARY KEY (id_pru)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
    );
}

function pigeon_profile_badges(PDO $pdo, string $idPru, string $idPub = ''): array
{
    if (preg_match('/^\S{12}$/u', trim($idPub))) {
        $stmt = $pdo->prepare(
            'SELECT image_pixel, description FROM pru_profile_badges
             WHERE id_pub = :id_pub ORDER BY position ASC LIMIT 24'
        );
        $stmt->execute([':id_pub' => trim($idPub)]);
    } else {
        return [];
    }
    return $stmt->fetchAll(PDO::FETCH_ASSOC) ?: [];
}

function pigeon_profile_valid_image_pixel(string $pixel): bool
{
    $parts = explode('|', trim($pixel));
    if (count($parts) !== 3 || !preg_match('/^P(\d{1,3})$/', $parts[0], $match)) {
        return false;
    }
    $paletteSize = (int)$match[1];
    $palette = explode(',', $parts[1]);
    $encoded = trim($parts[2]);
    if (
        $paletteSize < 1
        || $paletteSize > 256
        || count($palette) !== $paletteSize
        || strlen($encoded) !== 2048 && !($paletteSize <= 16 && strlen($encoded) === 1024)
        || !preg_match('/^[0-9a-fA-F]+$/', $encoded)
    ) {
        return false;
    }
    foreach ($palette as $color) {
        if (!preg_match('/^[0-9a-fA-F]{6}$/', $color)) return false;
    }
    $step = strlen($encoded) === 1024 ? 1 : 2;
    for ($i = 0; $i < strlen($encoded); $i += $step) {
        $index = hexdec(substr($encoded, $i, $step));
        if ($index >= $paletteSize) return false;
    }
    return true;
}

function pigeon_profile_badges_visible(PDO $pdo, string $idPru): bool
{
    $stmt = $pdo->prepare(
        'SELECT show_badges FROM pru_profile_settings WHERE id_pru = :id_pru LIMIT 1'
    );
    $stmt->execute([':id_pru' => $idPru]);
    $visible = $stmt->fetchColumn();
    return $visible === false || (int)$visible === 1;
}

function pigeon_profile_table_columns(PDO $pdo, string $table): array
{
    if (!in_array($table, ['actionhash', 'obj_kinship', 'pru_profile_badges'], true)) {
        throw new InvalidArgumentException('Tabela ActionHash inválida.');
    }
    $stmt = $pdo->prepare(
        'SELECT COLUMN_NAME FROM information_schema.COLUMNS
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :table_name'
    );
    $stmt->execute([':table_name' => $table]);
    return $stmt->fetchAll(PDO::FETCH_COLUMN) ?: [];
}

function pigeon_profile_planted_key($value): string
{
    $raw = (string)$value;
    $clean = preg_replace(
        '/^[\s\x{00A0}\x{200B}\x{FEFF}]+|[\s\x{00A0}\x{200B}\x{FEFF}]+$/u',
        '',
        $raw
    );
    if ($clean === null) $clean = trim($raw);
    return function_exists('mb_strtolower')
        ? mb_strtolower($clean, 'UTF-8')
        : strtolower($clean);
}

function pigeon_profile_action_truthy($value): bool
{
    return in_array(
        strtolower(trim((string)$value)),
        ['1', 'true', 'yes', 'sim', 'y', 'on'],
        true
    );
}

function pigeon_sync_profile_badges(PDO $pdo, string $idPru, string $idPub): bool
{
    $idPru = trim($idPru);
    $idPub = trim($idPub);
    if ($idPru === '' || !preg_match('/^\S{12}$/u', $idPub)) {
        return false;
    }

    try {
        $actionColumns = pigeon_profile_table_columns($pdo, 'actionhash');
        if (!in_array('owner', $actionColumns, true)) {
            throw new RuntimeException('actionhash.owner não está disponível.');
        }
        $actionFields = [
            'id',
            'typeobj',
            'image_pixel',
            'description',
            'content_json',
            'planted',
            'executes',
            'used',
        ];
        $selectFields = [];
        foreach ($actionFields as $field) {
            $selectFields[] = in_array($field, $actionColumns, true)
                ? "a.`$field`"
                : "NULL AS `$field`";
        }
        $orderBy = in_array('id', $actionColumns, true) ? ' ORDER BY a.id DESC' : '';
        $stmt = $pdo->prepare(
            'SELECT ' . implode(', ', $selectFields) . '
             FROM actionhash a WHERE a.owner = :owner' . $orderBy . ' LIMIT 500'
        );
        $stmt->execute([':owner' => $idPub]);
        $ownedObjects = $stmt->fetchAll(PDO::FETCH_ASSOC) ?: [];

        $parentByPlanted = [];
        $plantedKeys = [];
        foreach ($ownedObjects as $object) {
            $key = pigeon_profile_planted_key($object['planted'] ?? '');
            if ($key !== '') $plantedKeys[$key] = true;
        }
        $kinshipColumns = pigeon_profile_table_columns($pdo, 'obj_kinship');
        if (
            !in_array('typeobj', $actionColumns, true)
            && !in_array('typeobj', $kinshipColumns, true)
        ) {
            throw new RuntimeException('ActionHash não disponibiliza typeobj.');
        }
        if (
            !in_array('image_pixel', $actionColumns, true)
            && !in_array('image_pixel', $kinshipColumns, true)
        ) {
            throw new RuntimeException('ActionHash não disponibiliza image_pixel.');
        }
        if (
            (
                !in_array('typeobj', $actionColumns, true)
                || !in_array('image_pixel', $actionColumns, true)
            )
            && (
                !in_array('planted', $actionColumns, true)
                || !in_array('planted', $kinshipColumns, true)
            )
        ) {
            throw new RuntimeException('ActionHash não permite resolver o DNA do badge.');
        }
        if ($plantedKeys !== [] && in_array('planted', $kinshipColumns, true)) {
            $parentFields = ['planted'];
            foreach (['image_pixel', 'typeobj', 'description', 'content_json'] as $field) {
                if (in_array($field, $kinshipColumns, true)) {
                    $parentFields[] = $field;
                }
            }
            $parentPlaceholders = implode(
                ', ',
                array_fill(0, count($plantedKeys), '?')
            );
            $parentStmt = $pdo->prepare(
                'SELECT ' . implode(', ', array_map(
                    static fn(string $field): string => "`$field`",
                    $parentFields
                )) . "
                 FROM obj_kinship WHERE planted IN ($parentPlaceholders)"
            );
            $parentStmt->execute(array_keys($plantedKeys));
            foreach ($parentStmt->fetchAll(PDO::FETCH_ASSOC) as $parent) {
                $key = pigeon_profile_planted_key($parent['planted'] ?? '');
                if ($key !== '') $parentByPlanted[$key] = $parent;
            }
        }

        $badges = [];
        $seenPixels = [];
        foreach ($ownedObjects as $object) {
            if (
                pigeon_profile_action_truthy($object['used'] ?? false)
                || !in_array(
                    strtolower(trim((string)($object['executes'] ?? ''))),
                    ['', 'none'],
                    true
                )
            ) {
                continue;
            }
            $parentKey = pigeon_profile_planted_key($object['planted'] ?? '');
            $parent = $parentByPlanted[$parentKey] ?? [];
            $type = trim((string)($object['typeobj'] ?? ''));
            if ($type === '') $type = trim((string)($parent['typeobj'] ?? ''));
            if (strtolower($type) !== 'badge') continue;

            $pixel = trim((string)($parent['image_pixel'] ?? ''));
            if (!pigeon_profile_valid_image_pixel($pixel)) {
                $pixel = trim((string)($object['image_pixel'] ?? ''));
            }
            if (
                $pixel === ''
                || strlen($pixel) > 10000
                || !pigeon_profile_valid_image_pixel($pixel)
            ) {
                continue;
            }
            $pixelHash = hash('sha256', strtolower($pixel));
            if (isset($seenPixels[$pixelHash])) continue;
            $seenPixels[$pixelHash] = true;

            $objectMeta = json_decode(
                (string)($object['content_json'] ?? ''),
                true
            );
            if (
                is_array($objectMeta)
                && pigeon_profile_action_truthy($objectMeta['sale'] ?? false)
            ) {
                continue;
            }
            $parentMeta = json_decode(
                (string)($parent['content_json'] ?? ''),
                true
            );
            $description = '';
            if (
                is_array($objectMeta)
                && is_scalar($objectMeta['description'] ?? null)
            ) {
                $description = trim((string)$objectMeta['description']);
            }
            if (
                $description === ''
                && is_array($parentMeta)
                && is_scalar($parentMeta['description'] ?? null)
            ) {
                $description = trim((string)$parentMeta['description']);
            }
            if ($description === '') {
                $descriptionValue = $object['description'] ?? '';
                if (!is_scalar($descriptionValue) || trim((string)$descriptionValue) === '') {
                    $descriptionValue = $parent['description'] ?? '';
                }
                if (is_scalar($descriptionValue)) {
                    $description = trim((string)$descriptionValue);
                }
            }
            $badges[] = [
                'image_pixel' => $pixel,
                'image_pixel_hash' => $pixelHash,
                'description' => mb_substr($description, 0, 255),
            ];
            if (count($badges) >= 24) break;
        }

        $currentStmt = $pdo->prepare(
            'SELECT image_pixel_hash, description
             FROM pru_profile_badges WHERE id_pub = :id_pub
             ORDER BY position ASC LIMIT 24'
        );
        $currentStmt->execute([':id_pub' => $idPub]);
        $currentBadges = $currentStmt->fetchAll(PDO::FETCH_ASSOC) ?: [];
        $sameBadges = count($currentBadges) === count($badges);
        if ($sameBadges) {
            foreach ($badges as $position => $badge) {
                $current = $currentBadges[$position] ?? [];
                if (
                    (string)($current['image_pixel_hash'] ?? '') !== $badge['image_pixel_hash']
                    || (string)($current['description'] ?? '') !== $badge['description']
                ) {
                    $sameBadges = false;
                    break;
                }
            }
        }
        if ($sameBadges) return true;

        $pdo->beginTransaction();
        $badgeColumns = pigeon_profile_table_columns($pdo, 'pru_profile_badges');
        $deleteSql = 'DELETE FROM pru_profile_badges WHERE id_pub = :id_pub';
        $deleteParams = [':id_pub' => $idPub];
        if (in_array('id_pru', $badgeColumns, true)) {
            $deleteSql .= ' OR id_pru = :id_pru';
            $deleteParams[':id_pru'] = $idPru;
        }
        $pdo->prepare(
            $deleteSql
        )->execute($deleteParams);
        if ($badges !== []) {
            $insertColumns = ['id_pub', 'position', 'image_pixel', 'image_pixel_hash', 'description'];
            $insertValues = [':id_pub', ':position', ':image_pixel', ':image_pixel_hash', ':description'];
            if (in_array('id_pru', $badgeColumns, true)) {
                array_unshift($insertColumns, 'id_pru');
                array_unshift($insertValues, ':id_pru');
            }
            $insert = $pdo->prepare(
                'INSERT INTO pru_profile_badges (' . implode(', ', $insertColumns) . ')
                 VALUES (' . implode(', ', $insertValues) . ')'
            );
            foreach ($badges as $position => $badge) {
                $params = [
                    ':id_pub' => $idPub,
                    ':position' => $position,
                    ':image_pixel' => $badge['image_pixel'],
                    ':image_pixel_hash' => $badge['image_pixel_hash'],
                    ':description' => $badge['description'],
                ];
                if (in_array('id_pru', $badgeColumns, true)) {
                    $params[':id_pru'] = $idPru;
                }
                $insert->execute($params);
            }
        }
        $pdo->commit();
        return true;
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        error_log('[PigeonProfileBadges] ActionHash sync failed: ' . $e->getMessage());
        return false;
    }
}

// ── Switch de ações ───────────────────────────────────────────────────────────
switch ($action) {

    // ── Adicionar / Atualizar Contacto ────────────────────────────────────────
    case 'add_contact':
        $jsonInput    = json_decode(file_get_contents('php://input'), true);
        $novoIdPigeon = isset($jsonInput['id_friend']) ? trim($jsonInput['id_friend']) : '';
        $novoNome     = isset($jsonInput['name_friend']) ? trim($jsonInput['name_friend']) : '';

        if (empty($novoIdPigeon)) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'O Pigeon ID é obrigatório.']);
            break;
        }

        try {
            $amigoExiste = $db->select("SELECT id_pru FROM pru_nnm WHERE id_pru = :id LIMIT 1", [':id' => $novoIdPigeon]);
            if (empty($amigoExiste)) {
                echo json_encode(['status' => 'error', 'code' => 'PRU_404', 'message' => 'Pigeon ID não encontrado no sistema.']);
                break;
            }
            $nomeParaSalvar = !empty($novoNome) ? $novoNome : $novoIdPigeon;
            $pdo->prepare("INSERT INTO pru_tact (id_pru, id_friend, name_friend, blocked) VALUES (:id_pru, :id_friend, :name_friend, 0) ON DUPLICATE KEY UPDATE name_friend = :update_name")
                ->execute([':id_pru' => $id_pru_str, ':id_friend' => $novoIdPigeon, ':name_friend' => $nomeParaSalvar, ':update_name' => $nomeParaSalvar]);
            echo json_encode(['status' => 'success', 'action' => 'add_contact', 'message' => 'Contacto adicionado com sucesso.']);
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    // ── Lista de Contactos ────────────────────────────────────────────────────
    case 'get_contacts':
        $contactos = $db->select(
            "SELECT t.id_friend, t.name_friend,
                    COALESCE(n.prof_photo, '') AS prof_photo,
                    COALESCE(n.prof_verified, 0) AS prof_verified,
                    n.updated_at
             FROM pru_tact t
             LEFT JOIN pru_nnm n ON n.id_pru = t.id_friend
             WHERE t.id_pru = :id_pru
             ORDER BY t.name_friend ASC",
            [':id_pru' => $id_pru_str]
        );
        echo json_encode(['status' => 'success', 'action' => 'get_contacts', 'total' => count($contactos), 'data' => $contactos ?: []]);
        break;

    // ── Perfil Próprio ────────────────────────────────────────────────────────
    case 'get_profile':
        $pigeonStage = 'get_profile:badge_schema';
        pigeon_profile_badges_schema($pdo);
        $pigeonStage = 'get_profile:profile_query';
        $perfil = $db->select("SELECT id_pub, prof_bio, prof_photo, prof_verified FROM pru_nnm WHERE id_pru = :id_pru LIMIT 1", [':id_pru' => $id_pru_str]);
        $dadosPerfil = !empty($perfil) ? $perfil[0] : ['id_pub' => '', 'prof_bio' => '', 'prof_photo' => null, 'prof_verified' => 0];
        $idPub = trim((string)($dadosPerfil['id_pub'] ?? ''));
        $pigeonStage = 'get_profile:badge_sync';
        pigeon_sync_profile_badges($pdo, $id_pru_str, $idPub);
        $pigeonStage = 'get_profile:profile_response';
        $dadosPerfil['name'] = pigeon_profile_public_name($pdo, $id_pru_str);
        $dadosPerfil['badges'] = pigeon_profile_badges($pdo, $id_pru_str, $idPub);
        $dadosPerfil['show_badges'] = pigeon_profile_badges_visible($pdo, $id_pru_str) ? 1 : 0;
        echo json_encode(['status' => 'success', 'action' => 'get_profile',
            'data' => $dadosPerfil]);
        break;

    // ── Atualizar Perfil ──────────────────────────────────────────────────────
    case 'update_profile':
        pigeon_profile_badges_schema($pdo);
        $decodedInput = json_decode(file_get_contents('php://input'), true);
        $jsonInput   = is_array($decodedInput) ? $decodedInput : [];
        $bio         = isset($jsonInput['bio']) ? trim($jsonInput['bio']) : '';
        $imageBase64 = $jsonInput['photo'] ?? null;
        $hasShowBadges = array_key_exists('show_badges', $jsonInput);
        $showBadges  = !empty($jsonInput['show_badges']) ? 1 : 0;
        $hasBadges = is_array($jsonInput['badges'] ?? null);
        $badges      = $hasBadges ? $jsonInput['badges'] : [];
        $validBadges = [];
        $seenBadgePixels = [];
        foreach ($badges as $badge) {
            if (!is_array($badge)) continue;
            $pixel = trim((string)($badge['image_pixel'] ?? ''));
            if (
                $pixel === ''
                || strlen($pixel) > 10000
                || !pigeon_profile_valid_image_pixel($pixel)
            ) continue;
            $pixelHash = hash('sha256', strtolower($pixel));
            if (isset($seenBadgePixels[$pixelHash])) continue;
            $seenBadgePixels[$pixelHash] = true;
            $description = trim((string)($badge['description'] ?? ''));
            $validBadges[] = [
                'image_pixel' => $pixel,
                'image_pixel_hash' => $pixelHash,
                'description' => mb_substr($description, 0, 255),
            ];
        }
        if (count($validBadges) > 24) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_413', 'message' => 'O perfil aceita até 24 emblemas.']);
            break;
        }
        $mediaUrl    = null;

        if (!empty($imageBase64) && preg_match('/^data:image\/(\w+);base64,/', $imageBase64, $type)) {
            $data = base64_decode(substr($imageBase64, strpos($imageBase64, ',') + 1));
            if ($data !== false) {
                $ext  = strtolower($type[1]);
                $nome = 'avatar_' . $id_pru_str . '_' . time() . '.' . $ext;
                $dir  = __DIR__ . '/../assets/global/';
                if (!is_dir($dir)) mkdir($dir, 0755, true);
                $antigaFoto = $db->select("SELECT prof_photo FROM pru_nnm WHERE id_pru = :id_pru", [':id_pru' => $id_pru_str]);
                if (!empty($antigaFoto[0]['prof_photo'])) { @unlink(__DIR__ . '/..' . $antigaFoto[0]['prof_photo']); }
                if (file_put_contents($dir . $nome, $data)) { $mediaUrl = '/assets/global/' . $nome; }
            }
        }

        try {
            $pdo->beginTransaction();
            if ($mediaUrl) {
                $ok = $pdo->prepare("UPDATE pru_nnm SET prof_bio = :bio, prof_photo = :photo, updated_at = NOW() WHERE id_pru = :id_pru")
                          ->execute([':bio' => $bio, ':photo' => $mediaUrl, ':id_pru' => $id_pru_str]);
            } else {
                $ok = $pdo->prepare("UPDATE pru_nnm SET prof_bio = :bio, updated_at = NOW() WHERE id_pru = :id_pru")
                          ->execute([':bio' => $bio, ':id_pru' => $id_pru_str]);
            }
            if ($hasBadges) {
                $publicIdStmt = $pdo->prepare(
                    "SELECT COALESCE(NULLIF(TRIM(id_pub), ''), TRIM(id_pru))
                     FROM pru_nnm WHERE TRIM(id_pru) = TRIM(:id_pru) LIMIT 1"
                );
                $publicIdStmt->execute([':id_pru' => $id_pru_str]);
                $idPub = trim((string)$publicIdStmt->fetchColumn());
                if ($idPub === '') $idPub = $id_pru_str;
                $badgeColumns = pigeon_profile_table_columns($pdo, 'pru_profile_badges');
                $deleteSql = 'DELETE FROM pru_profile_badges WHERE id_pub = :id_pub';
                $deleteParams = [':id_pub' => $idPub];
                if (in_array('id_pru', $badgeColumns, true)) {
                    $deleteSql .= ' OR id_pru = :id_pru';
                    $deleteParams[':id_pru'] = $id_pru_str;
                }
                $pdo->prepare($deleteSql)->execute($deleteParams);
                $insertColumns = ['id_pub', 'position', 'image_pixel', 'image_pixel_hash', 'description'];
                $insertValues = [':id_pub', ':position', ':image_pixel', ':image_pixel_hash', ':description'];
                if (in_array('id_pru', $badgeColumns, true)) {
                    array_unshift($insertColumns, 'id_pru');
                    array_unshift($insertValues, ':id_pru');
                }
                $insertBadge = $pdo->prepare(
                    'INSERT INTO pru_profile_badges (' . implode(', ', $insertColumns) . ')
                     VALUES (' . implode(', ', $insertValues) . ')'
                );
                foreach ($validBadges as $position => $badge) {
                    $params = [
                        ':id_pub' => $idPub,
                        ':position' => $position,
                        ':image_pixel' => $badge['image_pixel'],
                        ':image_pixel_hash' => $badge['image_pixel_hash'],
                        ':description' => $badge['description'],
                    ];
                    if (in_array('id_pru', $badgeColumns, true)) {
                        $params[':id_pru'] = $id_pru_str;
                    }
                    $insertBadge->execute($params);
                }
            }
            if ($hasShowBadges) {
                $pdo->prepare(
                    'INSERT INTO pru_profile_settings (id_pru, show_badges)
                     VALUES (:id_pru, :show_badges)
                     ON DUPLICATE KEY UPDATE show_badges = :updated_show_badges'
                )->execute([
                    ':id_pru' => $id_pru_str,
                    ':show_badges' => $showBadges,
                    ':updated_show_badges' => $showBadges,
                ]);
            }
            $pdo->commit();
            echo json_encode($ok
                ? ['status' => 'success', 'action' => 'update_profile', 'prof_photo' => $mediaUrl]
                : ['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao atualizar o perfil.']);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    // ── Perfil Completo de Amigo (Modal) ──────────────────────────────────────
    case 'get_profile_full':
        if (!$id_friend_str) { echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'ID do amigo nao informado.']); exit; }
        $pigeonStage = 'get_profile_full:badge_schema';
        pigeon_profile_badges_schema($pdo);

        $pigeonStage = 'get_profile_full:profile_query';
        $contacto    = $db->select("SELECT name_friend FROM pru_tact WHERE id_pru = :id_pru AND id_friend = :id_friend LIMIT 1", [':id_pru' => $id_pru_str, ':id_friend' => $id_friend_str]);
        $eContacto   = !empty($contacto);
        $nomeSalvo   = ($eContacto && !empty($contacto[0]['name_friend'])) ? $contacto[0]['name_friend'] : null;
        $perfil      = $db->select("SELECT id_pub, prof_bio, prof_photo, prof_verified, updated_at FROM pru_nnm WHERE id_pru = :id_friend LIMIT 1", [':id_friend' => $id_friend_str]);
        $dadosPerfil = !empty($perfil) ? $perfil[0] : ['id_pub' => '', 'prof_bio' => 'Sem biografia disponível.', 'prof_photo' => '', 'prof_verified' => 0, 'updated_at' => null];
        $idPubAmigo = trim((string)($dadosPerfil['id_pub'] ?? ''));
        $pigeonStage = 'get_profile_full:badge_sync';
        pigeon_sync_profile_badges($pdo, $id_friend_str, $idPubAmigo);
        $pigeonStage = 'get_profile_full:profile_response';
        $dadosPerfil['name'] = pigeon_profile_public_name($pdo, $id_friend_str);
        $showBadges = pigeon_profile_badges_visible($pdo, $id_friend_str);
        $dadosPerfil['badges'] = $showBadges
            ? pigeon_profile_badges($pdo, $id_friend_str, $idPubAmigo)
            : [];
        $dadosPerfil['show_badges'] = $showBadges ? 1 : 0;

        $ultimoPost = null;
        if ($eContacto) {
            $post = $db->select("SELECT id, content, media_url, media_type, created_at FROM pru_feed WHERE id_pru_author = :id_friend ORDER BY created_at DESC LIMIT 1", [':id_friend' => $id_friend_str]);
            if (!empty($post)) $ultimoPost = $post[0];
        }

        echo json_encode(['status' => 'success', 'action' => 'get_profile_full', 'is_contact' => $eContacto, 'custom_name' => $nomeSalvo, 'profile' => $dadosPerfil, 'last_post' => $ultimoPost]);
        break;

    // ── Mensagens ─────────────────────────────────────────────────────────────
    case 'get_mails':
        $nomeSalvo = null; $fotoAmigo = null; $seloAmigo = 0;

        if ($id_friend_str) {
            $c = $db->select("SELECT name_friend FROM pru_tact WHERE id_pru = :id_pru AND id_friend = :id_friend LIMIT 1", [':id_pru' => $id_pru_str, ':id_friend' => $id_friend_str]);
            $nomeSalvo = !empty($c[0]['name_friend']) ? $c[0]['name_friend'] : null;
            $p = $db->select("SELECT prof_photo, prof_verified FROM pru_nnm WHERE id_pru = :id_friend LIMIT 1", [':id_friend' => $id_friend_str]);
            if (!empty($p)) { $fotoAmigo = $p[0]['prof_photo']; $seloAmigo = $p[0]['prof_verified']; }

            $sql = "SELECT m.id_mail, m.id_pru_from, m.id_pru_to, m.content, COALESCE(m.seed,'') AS seed,
                           DATE_FORMAT(m.created_at,'%d/%m/%Y %H:%i') AS created_at, m.viewed_to,
                           COALESCE(t.name_friend,'') AS name_friend,
                           COALESCE(n.prof_verified,0) AS prof_verified, COALESCE(n.prof_photo,'') AS prof_photo
                    FROM pru_mail m
                    LEFT JOIN pru_tact t ON t.id_pru = :owner AND t.id_friend = :friend_join
                    LEFT JOIN pru_nnm n  ON n.id_pru = :friend_ver
                    WHERE ((m.id_pru_from = :pru_from AND m.id_pru_to = :pru_to) OR (m.id_pru_from = :friend_from AND m.id_pru_to = :pru_owner))
                    ORDER BY m.id_mail ASC";
            $mensagens = $db->select($sql, [':owner' => $id_pru_str, ':friend_join' => $id_friend_str, ':friend_ver' => $id_friend_str,
                ':pru_from' => $id_pru_str, ':pru_to' => $id_friend_str, ':friend_from' => $id_friend_str, ':pru_owner' => $id_pru_str]);

            $pdo->prepare("UPDATE pru_mail SET viewed_to = NOW() WHERE id_pru_from = :from AND id_pru_to = :to AND viewed_to IS NULL")
                ->execute([':from' => $id_friend_str, ':to' => $id_pru_str]);
        } else {
            $sql = "SELECT m.id_mail, m.id_pru_from, m.id_pru_to, m.content, COALESCE(m.seed,'') AS seed,
                           DATE_FORMAT(m.created_at,'%d/%m/%Y %H:%i') AS created_at, m.viewed_to,
                           COALESCE(t.name_friend,'') AS name_friend,
                           COALESCE(n.prof_verified,0) AS prof_verified, COALESCE(n.prof_photo,'') AS prof_photo
                    FROM pru_mail m
                    LEFT JOIN pru_tact t ON t.id_pru = :pru_owner_t AND t.id_friend = IF(m.id_pru_from = :pru_self_t1, m.id_pru_to, m.id_pru_from)
                    LEFT JOIN pru_nnm n  ON n.id_pru = IF(m.id_pru_from = :pru_self_t2, m.id_pru_to, m.id_pru_from)
                    WHERE m.id_pru_from = :pru_self_w1 OR m.id_pru_to = :pru_self_w2
                    ORDER BY m.id_mail DESC";
            $mensagens = $db->select($sql, [':pru_owner_t' => $id_pru_str, ':pru_self_t1' => $id_pru_str, ':pru_self_t2' => $id_pru_str, ':pru_self_w1' => $id_pru_str, ':pru_self_w2' => $id_pru_str]);
        }

        echo json_encode(['status' => 'success', 'action' => 'get_mails', 'id_pru' => $id_pru_str,
            'contact_name' => $nomeSalvo, 'contact_photo' => $fotoAmigo, 'prof_verified' => $seloAmigo,
            'mode' => $id_friend_str ? 'history' : 'inbox', 'total' => count($mensagens), 'data' => $mensagens ?: []]);
        break;

    // ── Apagar Conversa ───────────────────────────────────────────────────────
    case 'delete_chat':
        $input     = json_decode(file_get_contents('php://input'), true);
        $id_target = $input['id_friend'] ?? '';
        if (!empty($id_target)) {
            $pdo->prepare("DELETE FROM pru_mail WHERE (id_pru_from = :p1 AND id_pru_to = :f1) OR (id_pru_from = :f2 AND id_pru_to = :p2)")
                ->execute([':p1' => $id_pru_str, ':f1' => $id_target, ':f2' => $id_target, ':p2' => $id_pru_str]);
            echo json_encode(['status' => 'success', 'action' => 'delete_chat']);
        } else {
            echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'ID do amigo nao fornecido.']);
        }
        break;

    // ── Renomear Contacto ─────────────────────────────────────────────────────
    case 'rename_friend':
        $input     = json_decode(file_get_contents('php://input'), true);
        $id_target = $input['id_friend'] ?? '';
        $new_name  = $input['new_name']  ?? '';
        if (!empty($id_target) && !empty($new_name)) {
            $pdo->prepare("INSERT INTO pru_tact (id_pru, id_friend, name_friend, blocked) VALUES (:id_pru, :id_friend, :new_name, 0) ON DUPLICATE KEY UPDATE name_friend = :update_name")
                ->execute([':id_pru' => $id_pru_str, ':id_friend' => $id_target, ':new_name' => $new_name, ':update_name' => $new_name]);
            echo json_encode(['status' => 'success', 'action' => 'rename_friend']);
        } else {
            echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Dados invalidos para renomear.']);
        }
        break;

    // ── Status de Presença ────────────────────────────────────────────────────
    case 'get_status':
        $row = $db->select("SELECT updated_at FROM pru_nnm WHERE id_pru = :pru LIMIT 1", [':pru' => $id_friend_str]);
        if (empty($row) || empty($row[0]['updated_at'])) { echo json_encode(['status' => 'success', 'label' => 'desconhecido']); break; }
        $diff = time() - strtotime($row[0]['updated_at']);
        if      ($diff < 60)    $label = 'online';
        elseif  ($diff < 3600)  $label = 'há ' . floor($diff / 60) . ' min';
        elseif  ($diff < 86400) $label = 'há ' . floor($diff / 3600) . 'h';
        else                    $label = 'há ' . floor($diff / 86400) . 'd';
        echo json_encode(['status' => 'success', 'label' => $label, 'diff_segundos' => $diff]);
        break;

    // ── Enviar Mensagem ───────────────────────────────────────────────────────
    case 'send_mail':
        $jsonInput = json_decode(file_get_contents('php://input'), true);
        $id_to     = isset($jsonInput['id_to'])   ? trim($jsonInput['id_to'])   : null;
        $content   = isset($jsonInput['content'])  ? trim($jsonInput['content']) : null;

        if (!$id_to || !$content)                { echo json_encode(['status' => 'error', 'code' => 'PRU_401', 'message' => 'id_to ou content ausentes.']); exit; }
        if (mb_strlen($content) > 512)           { echo json_encode(['status' => 'error', 'code' => 'PRU_413', 'message' => 'Mensagem excede 512 caracteres.']); exit; }

        try {
            $seedVoucher = otts_incubar($pdo, $id_pru_str, $content, $id_to);

            $stmt = $pdo->prepare("INSERT INTO pru_mail (id_pru_from, id_pru_to, content, seed, created_at) VALUES (:from, :to, :content, :seed, NOW())");
            if ($stmt->execute([':from' => $id_pru_str, ':to' => $id_to, ':content' => $content, ':seed' => $seedVoucher])) {
                pigeon_track_route($pdo, $id_pru_str, $id_to, 'Mensagem', 'normal');
                echo json_encode(['status' => 'success', 'action' => 'send_mail', 'id_mail' => $pdo->lastInsertId(), 'seed' => $seedVoucher]);
            } else {
                echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao gravar no banco.']);
            }
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    // ── PTT: Enviar Áudio ─────────────────────────────────────────────────────
    case 'send_beep':
        $id_to = $_POST['id_to'] ?? null;
        if (!$id_to || !isset($_FILES['audio_file'])) { echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Parametros ou ficheiro de audio ausentes.']); exit; }

        $audioFicheiro = $_FILES['audio_file'];
        if ($audioFicheiro['error'] !== UPLOAD_ERR_OK) { echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro no upload do ficheiro.']); exit; }

        $dir  = __DIR__ . '/../assets/sounds/talkie/';
        if (!is_dir($dir)) mkdir($dir, 0755, true);
        $ext  = pathinfo($audioFicheiro['name'], PATHINFO_EXTENSION) ?: 'webm';
        $nome = 'beep_' . $id_pru_str . '_' . time() . '.' . $ext;
        $url  = '/assets/sounds/talkie/' . $nome;

        if (move_uploaded_file($audioFicheiro['tmp_name'], $dir . $nome)) {
            try {
                $pdo->prepare("INSERT INTO pru_beep (id_pru_from, id_pru_to, file_url, created_at) VALUES (:from, :to, :file_url, NOW())")
                    ->execute([':from' => $id_pru_str, ':to' => $id_to, ':file_url' => $url]);
                pigeon_track_route($pdo, $id_pru_str, (string)$id_to, 'Walkie-Talkie', 'normal');
                echo json_encode(['status' => 'success', 'action' => 'send_beep', 'id_beep' => $pdo->lastInsertId()]);
            } catch (PDOException $e) {
                @unlink($dir . $nome);
                echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
            }
        } else {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Falha ao guardar o ficheiro no disco.']);
        }
        break;

    // ── PTT: Buscar Áudios ────────────────────────────────────────────────────
    case 'get_beeps':
        try {
            $beeps = $db->select("SELECT id, file_url FROM pru_beep WHERE id_pru_to = :meu_id ORDER BY created_at ASC LIMIT 1", [':meu_id' => $id_pru_str]);
            echo json_encode(['status' => 'success', 'action' => 'get_beeps', 'data' => !empty($beeps) ? $beeps[0] : null]);
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    // ── PTT: Apagar Áudio ─────────────────────────────────────────────────────
    case 'delete_beep':
        $id_beep = $_REQUEST['id_beep'] ?? null;
        if (!$id_beep) { echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'ID do beep ausente.']); exit; }
        try {
            $beep = $db->select("SELECT file_url FROM pru_beep WHERE id = :id_beep AND id_pru_to = :meu_id", [':id_beep' => $id_beep, ':meu_id' => $id_pru_str]);
            if (!empty($beep)) {
                @unlink($_SERVER['DOCUMENT_ROOT'] . $beep[0]['file_url']);
                $pdo->prepare("DELETE FROM pru_beep WHERE id = :id_beep")->execute([':id_beep' => $id_beep]);
                echo json_encode(['status' => 'success', 'action' => 'delete_beep']);
            } else {
                echo json_encode(['status' => 'error', 'code' => 'PRU_404', 'message' => 'Beep nao encontrado.']);
            }
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro PDO: ' . $e->getMessage()]);
        }
        break;

    // ── Preferência PoP Mining: leitura ──────────────────────────────────────
    case 'get_pop_preference':
        $row = $db->select(
            "SELECT pop_ativo FROM pru_nnm WHERE id_pru = :pru LIMIT 1",
            [':pru' => $id_pru_str]
        );
        $ativo = !empty($row) && (bool)$row[0]['pop_ativo'];
        echo json_encode(['status' => 'success', 'pop_ativo' => $ativo]);
        break;

    // ── Preferência PoP Mining: escrita ──────────────────────────────────────
    case 'set_pop_preference':
        $input    = json_decode(file_get_contents('php://input'), true);
        $popAtivo = isset($input['pop_ativo']) ? (int)(bool)$input['pop_ativo'] : 0;
        try {
            $pdo->prepare(
                "INSERT INTO pru_nnm (id_pru, id_pub, pop_ativo, updated_at)
                 VALUES (:pru, :pub, :pop, NOW())
                 ON DUPLICATE KEY UPDATE pop_ativo = :pop2, updated_at = NOW()"
            )->execute([
                ':pru'  => $id_pru_str,
                ':pub'  => $id_pru_str,
                ':pop'  => $popAtivo,
                ':pop2' => $popAtivo,
            ]);
            echo json_encode(['status' => 'success', 'pop_ativo' => (bool)$popAtivo]);
        } catch (PDOException $e) {
            echo json_encode(['status' => 'error', 'code' => 'PRU_500', 'message' => $e->getMessage()]);
        }
        break;
}
