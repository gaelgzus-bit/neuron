<?php
/**
 * Pigeon chat media and group PTT actions, routed by orp0141.php.
 */

if (!defined('PIGEON_PTT_MAX_MEMBERS')) {
    define('PIGEON_PTT_MAX_MEMBERS', 20);
}
if (!defined('PIGEON_PTT_SEND_COOLDOWN_SECONDS')) {
    define('PIGEON_PTT_SEND_COOLDOWN_SECONDS', 5);
}

if (defined('PIGEON_CHAT_DISPATCHED')) {
    $action = (string)$action;
    $idPru = (string)$id_pru_str;
} else {
    header('Content-Type: application/json; charset=utf-8');
    header('Access-Control-Allow-Origin: *');
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type');

    if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
        exit(0);
    }

    defined('TTS') || define('TTS', true);
    $domain = '.enxos.online';
    session_set_cookie_params(0, '/', $domain, true, true);
    if (session_status() === PHP_SESSION_NONE) {
        session_start();
    }

    $relativeDependency = __DIR__ . '/../../../../enxos.online/tts/s/sdu1730.php';
    $absoluteDependency = ($_SERVER['DOCUMENT_ROOT'] ?? '') . '/../../enxos.online/tts/s/sdu1730.php';
    if (file_exists($relativeDependency)) {
        require_once $relativeDependency;
    } elseif (file_exists($absoluteDependency)) {
        require_once $absoluteDependency;
    } else {
        http_response_code(500);
        echo json_encode(['status' => 'error', 'code' => 'ENX_404', 'message' => 'sdu1730.php nao localizado.']);
        exit;
    }

    $action = (string)($_REQUEST['action'] ?? '');
    $idPru = trim((string)($_REQUEST['id_pru'] ?? ''));
    $dtts = trim((string)($_REQUEST['dtts'] ?? ''));
    if ($action === '' || $idPru === '' || $dtts === '') {
        echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Parametros ausentes.']);
        exit;
    }

    $db = EnxDB::getInstance();
    $pdo = $db->getConnection();
    $tokenRows = $db->select(
        'SELECT COUNT(*) AS valido FROM pru_tts WHERE id_pub = :id_pru AND dtts = :dtts',
        [':id_pru' => $idPru, ':dtts' => $dtts]
    );
    if (empty($tokenRows[0]['valido']) || (int)$tokenRows[0]['valido'] < 1) {
        echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Token DTTS invalido ou sessao expirada.']);
        exit;
    }

    $db->execute(
        'INSERT INTO pru_nnm (id_pru, id_pub, updated_at) VALUES (:pru, :pub, NOW())
         ON DUPLICATE KEY UPDATE updated_at = NOW()',
        [':pru' => $idPru, ':pub' => $idPru]
    );
}

function pigeon_chat_reply(array $payload): void
{
    echo json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function pigeon_chat_body(): array
{
    $body = json_decode(file_get_contents('php://input'), true);
    return is_array($body) ? $body : [];
}

function pigeon_chat_ensure_schema(PDO $pdo): void
{
    $columns = [
        'type_mail' => "ALTER TABLE pru_mail ADD COLUMN type_mail VARCHAR(10) NOT NULL DEFAULT 'text'",
        'media_url' => 'ALTER TABLE pru_mail ADD COLUMN media_url VARCHAR(1000) DEFAULT NULL',
    ];
    foreach ($columns as $column => $ddl) {
        $check = $pdo->prepare(
            'SELECT COUNT(*) FROM information_schema.COLUMNS
             WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :table_name AND COLUMN_NAME = :column_name'
        );
        $check->execute([':table_name' => 'pru_mail', ':column_name' => $column]);
        if ((int)$check->fetchColumn() === 0) {
            $pdo->exec($ddl);
        }
    }

    $pdo->exec(
        "CREATE TABLE IF NOT EXISTS pru_ptt_groups (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
            name VARCHAR(80) NOT NULL,
            id_pru_creator VARCHAR(32) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (id),
            KEY idx_creator (id_pru_creator)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
    );
    $pdo->exec(
        "CREATE TABLE IF NOT EXISTS pru_ptt_group_members (
            id_group BIGINT UNSIGNED NOT NULL,
            id_pru VARCHAR(32) NOT NULL,
            blocked TINYINT(1) NOT NULL DEFAULT 0,
            left_at DATETIME DEFAULT NULL,
            joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (id_group, id_pru),
            KEY idx_member (id_pru, left_at),
            CONSTRAINT fk_pigeon_group_member_group FOREIGN KEY (id_group)
                REFERENCES pru_ptt_groups(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
    );
    $pdo->exec(
        "CREATE TABLE IF NOT EXISTS pru_ptt_group_beeps (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
            id_group BIGINT UNSIGNED NOT NULL,
            id_pru_from VARCHAR(32) NOT NULL,
            file_url VARCHAR(1000) NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (id),
            KEY idx_group_created (id_group, created_at),
            CONSTRAINT fk_pigeon_group_beep_group FOREIGN KEY (id_group)
                REFERENCES pru_ptt_groups(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
    );
    $beepIndex = $pdo->prepare(
        "SELECT COUNT(*) FROM information_schema.STATISTICS
         WHERE TABLE_SCHEMA = DATABASE()
           AND TABLE_NAME = 'pru_ptt_group_beeps'
           AND INDEX_NAME = 'idx_group_sender_created'"
    );
    $beepIndex->execute();
    if ((int)$beepIndex->fetchColumn() === 0) {
        $pdo->exec(
            'ALTER TABLE pru_ptt_group_beeps
             ADD KEY idx_group_sender_created (id_group, id_pru_from, created_at)'
        );
    }
    $pdo->exec(
        "CREATE TABLE IF NOT EXISTS pru_ptt_group_deliveries (
            id_beep BIGINT UNSIGNED NOT NULL,
            id_pru_to VARCHAR(32) NOT NULL,
            heard_at DATETIME DEFAULT NULL,
            PRIMARY KEY (id_beep, id_pru_to),
            KEY idx_pending (id_pru_to, heard_at),
            CONSTRAINT fk_pigeon_group_delivery_beep FOREIGN KEY (id_beep)
                REFERENCES pru_ptt_group_beeps(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
    );
}

function pigeon_chat_write_upload(string $encoded, string $kind, string $mime): ?string
{
    $bytes = base64_decode($encoded, true);
    if ($bytes === false || $bytes === '' || strlen($bytes) > 5 * 1024 * 1024) {
        return null;
    }
    if ($kind === 'image') {
        $image = @getimagesizefromstring($bytes);
        if (
            $image === false
            || ($image['mime'] ?? '') !== $mime
            || (int)$image[0] > 8000
            || (int)$image[1] > 8000
            || (int)$image[0] * (int)$image[1] > 32000000
        ) {
            return null;
        }
        $mimeToExtension = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
    } else {
        $mimeToExtension = [
            'audio/mp4' => ['extension' => 'm4a', 'detected' => ['audio/mp4', 'video/mp4']],
            'audio/aac' => ['extension' => 'aac', 'detected' => ['audio/aac', 'audio/x-hx-aac-adts']],
            'audio/wav' => ['extension' => 'wav', 'detected' => ['audio/wav', 'audio/x-wav']],
            'audio/webm' => ['extension' => 'webm', 'detected' => ['audio/webm', 'video/webm']],
        ];
        if (!isset($mimeToExtension[$mime])) {
            return null;
        }
        $detectedMime = (new finfo(FILEINFO_MIME_TYPE))->buffer($bytes);
        if (!in_array($detectedMime, $mimeToExtension[$mime]['detected'], true)) {
            return null;
        }
        $mimeToExtension = array_map(
            static fn (array $fileType): string => $fileType['extension'],
            $mimeToExtension
        );
    }
    if (!isset($mimeToExtension[$mime])) {
        return null;
    }
    $directory = __DIR__ . '/../assets/' . ($kind === 'image' ? 'global' : 'sounds/talkie') . '/';
    if (!is_dir($directory) && !mkdir($directory, 0755, true) && !is_dir($directory)) {
        return null;
    }
    $fileName = 'chat_' . bin2hex(random_bytes(16)) . '.' . $mimeToExtension[$mime];
    if (file_put_contents($directory . $fileName, $bytes, LOCK_EX) === false) {
        return null;
    }
    return '/assets/' . ($kind === 'image' ? 'global' : 'sounds/talkie') . '/' . $fileName;
}

function pigeon_chat_is_member(PDO $pdo, int $groupId, string $idPru, bool $allowBlocked = false): bool
{
    $sql = 'SELECT COUNT(*) FROM pru_ptt_group_members
            WHERE id_group = :group_id AND id_pru = :id_pru AND left_at IS NULL';
    if (!$allowBlocked) {
        $sql .= ' AND blocked = 0';
    }
    $stmt = $pdo->prepare($sql);
    $stmt->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
    return (int)$stmt->fetchColumn() > 0;
}

function pigeon_chat_require_contact(PDO $pdo, string $owner, string $contact): void
{
    $stmt = $pdo->prepare(
        'SELECT COUNT(*) FROM pru_tact WHERE id_pru = :owner AND id_friend = :contact'
    );
    $stmt->execute([':owner' => $owner, ':contact' => $contact]);
    if ((int)$stmt->fetchColumn() < 1) {
        throw new RuntimeException('Somente contatos podem ser adicionados ao grupo.');
    }
}

function pigeon_chat_normalize_group_members(array $members, string $owner): array
{
    $normalized = [];
    foreach ($members as $member) {
        $id = trim((string)$member);
        if ($id === '' || $id === $owner) continue;
        $normalized[$id] = $id;
    }
    return array_values($normalized);
}

function pigeon_chat_validate_group_capacity(
    PDO $pdo,
    int $groupId,
    array $memberIds
): void {
    if ($memberIds === []) return;
    $placeholders = implode(', ', array_fill(0, count($memberIds), '?'));
    $stmt = $pdo->prepare(
        "SELECT COUNT(*) FROM pru_ptt_group_members
         WHERE id_group = ? AND left_at IS NULL AND id_pru IN ($placeholders)"
    );
    $stmt->execute(array_merge([$groupId], $memberIds));
    $alreadyActive = (int)$stmt->fetchColumn();
    $currentCountStmt = $pdo->prepare(
        'SELECT COUNT(*) FROM pru_ptt_group_members
         WHERE id_group = :group_id AND left_at IS NULL'
    );
    $currentCountStmt->execute([':group_id' => $groupId]);
    $currentCount = (int)$currentCountStmt->fetchColumn();
    $newMembers = count($memberIds) - $alreadyActive;
    if ($currentCount + $newMembers > PIGEON_PTT_MAX_MEMBERS) {
        pigeon_chat_reply([
            'status' => 'error',
            'code' => 'PRU_413',
            'message' => 'Um grupo PTT pode ter no máximo 20 participantes ativos.',
        ]);
    }
}

function pigeon_chat_cleanup_complete_beeps(PDO $pdo, int $groupId, array $beepIds): void
{
    $pending = $pdo->prepare(
        'SELECT COUNT(*) FROM pru_ptt_group_deliveries WHERE id_beep = :beep_id AND heard_at IS NULL'
    );
    $file = $pdo->prepare(
        'SELECT file_url FROM pru_ptt_group_beeps WHERE id = :beep_id AND id_group = :group_id'
    );
    $delete = $pdo->prepare(
        'DELETE FROM pru_ptt_group_beeps WHERE id = :beep_id AND id_group = :group_id'
    );
    foreach (array_unique(array_map('intval', $beepIds)) as $beepId) {
        if ($beepId < 1) {
            continue;
        }
        $pending->execute([':beep_id' => $beepId]);
        if ((int)$pending->fetchColumn() !== 0) {
            continue;
        }
        $file->execute([':beep_id' => $beepId, ':group_id' => $groupId]);
        $url = $file->fetchColumn();
        if (is_string($url) && $url !== '') {
            $path = rtrim((string)($_SERVER['DOCUMENT_ROOT'] ?? ''), '/') . $url;
            if (is_file($path)) {
                unlink($path);
            }
        }
        $delete->execute([':beep_id' => $beepId, ':group_id' => $groupId]);
    }
}

try {
    pigeon_chat_ensure_schema($pdo);

    switch ($action) {
        case 'get_inbox':
            $rows = $db->select(
                "SELECT m.id_mail, m.id_pru_from, m.id_pru_to, m.content,
                        COALESCE(m.type_mail, 'text') AS type_mail, COALESCE(m.media_url, '') AS media_url,
                        DATE_FORMAT(m.created_at, '%Y-%m-%d %H:%i:%s') AS created_at, m.viewed_to,
                        COALESCE(t.name_friend, '') AS name_friend,
                        COALESCE(n.prof_verified, 0) AS prof_verified, COALESCE(n.prof_photo, '') AS prof_photo
                 FROM pru_mail m
                 LEFT JOIN pru_tact t ON t.id_pru = :owner AND t.id_friend = IF(m.id_pru_from = :self1, m.id_pru_to, m.id_pru_from)
                 LEFT JOIN pru_nnm n ON n.id_pru = IF(m.id_pru_from = :self2, m.id_pru_to, m.id_pru_from)
                 WHERE m.id_pru_from = :from_id OR m.id_pru_to = :to_id
                 ORDER BY m.id_mail DESC",
                [':owner' => $idPru, ':self1' => $idPru, ':self2' => $idPru, ':from_id' => $idPru, ':to_id' => $idPru]
            );
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'data' => $rows ?: []]);

        case 'get_messages':
            $friend = trim((string)($_REQUEST['id_friend'] ?? ''));
            if ($friend === '') {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_400', 'message' => 'ID do contato ausente.']);
            }
            $rows = $db->select(
                "SELECT m.id_mail, m.id_pru_from, m.id_pru_to, m.content,
                        COALESCE(m.type_mail, 'text') AS type_mail, COALESCE(m.media_url, '') AS media_url,
                        DATE_FORMAT(m.created_at, '%Y-%m-%d %H:%i:%s') AS created_at, m.viewed_to
                 FROM pru_mail m
                 WHERE (m.id_pru_from = :from1 AND m.id_pru_to = :to1)
                    OR (m.id_pru_from = :from2 AND m.id_pru_to = :to2)
                 ORDER BY m.id_mail ASC",
                [':from1' => $idPru, ':to1' => $friend, ':from2' => $friend, ':to2' => $idPru]
            );
            $pdo->prepare(
                'UPDATE pru_mail SET viewed_to = NOW()
                 WHERE id_pru_from = :sender AND id_pru_to = :recipient AND viewed_to IS NULL'
            )->execute([':sender' => $friend, ':recipient' => $idPru]);
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'data' => $rows ?: []]);

        case 'send_message':
            $body = pigeon_chat_body();
            $recipient = trim((string)($body['id_to'] ?? ''));
            $type = strtolower(trim((string)($body['type_mail'] ?? 'text')));
            $content = trim((string)($body['content'] ?? ''));
            if ($recipient === '' || !in_array($type, ['text', 'ptt', 'image'], true)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Destinatario ou tipo de mensagem invalido.']);
            }
            if ($type === 'text' && ($content === '' || mb_strlen($content) > 512)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Mensagem vazia ou acima de 512 caracteres.']);
            }
            $mediaUrl = null;
            if ($type === 'image') {
                $image = (string)($body['image'] ?? '');
                if (!preg_match('/^data:(image\/(?:jpeg|png|webp));base64,(.+)$/s', $image, $match)) {
                    pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Imagem ausente ou formato invalido.']);
                }
                $mediaUrl = pigeon_chat_write_upload($match[2], 'image', $match[1]);
            } elseif ($type === 'ptt') {
                $mediaUrl = pigeon_chat_write_upload(
                    (string)($body['audio'] ?? ''),
                    'audio',
                    strtolower((string)($body['audio_mime'] ?? ''))
                );
            }
            if ($type !== 'text' && $mediaUrl === null) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_413', 'message' => 'Falha no upload ou arquivo acima de 5 MB.']);
            }
            $stmt = $pdo->prepare(
                'INSERT INTO pru_mail (id_pru_from, id_pru_to, content, type_mail, media_url, created_at)
                 VALUES (:from_id, :to_id, :content, :type_mail, :media_url, NOW())'
            );
            $stmt->execute([
                ':from_id' => $idPru,
                ':to_id' => $recipient,
                ':content' => $content,
                ':type_mail' => $type,
                ':media_url' => $mediaUrl,
            ]);
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'id_mail' => $pdo->lastInsertId()]);

        case 'list_groups':
            $stmt = $pdo->prepare(
                'SELECT g.id, g.name, m.blocked,
                        (SELECT COUNT(*) FROM pru_ptt_group_members active
                         WHERE active.id_group = g.id AND active.left_at IS NULL) AS member_count
                 FROM pru_ptt_groups g
                 JOIN pru_ptt_group_members m ON m.id_group = g.id AND m.id_pru = :id_pru
                 WHERE m.left_at IS NULL ORDER BY g.name'
            );
            $stmt->execute([':id_pru' => $idPru]);
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'data' => $stmt->fetchAll(PDO::FETCH_ASSOC)]);

        case 'create_group':
            $body = pigeon_chat_body();
            $name = trim((string)($body['name'] ?? ''));
            $members = pigeon_chat_normalize_group_members(
                is_array($body['members'] ?? null) ? $body['members'] : [],
                $idPru
            );
            if ($name === '' || mb_strlen($name) > 80) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Nome do grupo invalido.']);
            }
            if (count($members) + 1 > PIGEON_PTT_MAX_MEMBERS) {
                pigeon_chat_reply([
                    'status' => 'error',
                    'code' => 'PRU_413',
                    'message' => 'Um grupo PTT pode ter no máximo 20 participantes ativos.',
                ]);
            }
            $pdo->beginTransaction();
            $pdo->prepare('INSERT INTO pru_ptt_groups (name, id_pru_creator) VALUES (:name, :creator)')
                ->execute([':name' => $name, ':creator' => $idPru]);
            $groupId = (int)$pdo->lastInsertId();
            $memberInsert = $pdo->prepare(
                'INSERT INTO pru_ptt_group_members (id_group, id_pru) VALUES (:group_id, :id_pru)'
            );
            $memberInsert->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
            foreach ($members as $member) {
                $member = trim($member);
                if ($member === '' || $member === $idPru) {
                    continue;
                }
                pigeon_chat_require_contact($pdo, $idPru, $member);
                $memberInsert->execute([':group_id' => $groupId, ':id_pru' => $member]);
            }
            $pdo->commit();
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'group_id' => $groupId]);

        case 'add_group_members':
            $body = pigeon_chat_body();
            $groupId = (int)($body['group_id'] ?? 0);
            $members = pigeon_chat_normalize_group_members(
                is_array($body['members'] ?? null) ? $body['members'] : [],
                $idPru
            );
            if ($groupId < 1 || !pigeon_chat_is_member($pdo, $groupId, $idPru)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Acesso ao grupo negado.']);
            }
            $pdo->beginTransaction();
            $pdo->prepare(
                'SELECT id FROM pru_ptt_groups WHERE id = :group_id FOR UPDATE'
            )->execute([':group_id' => $groupId]);
            pigeon_chat_validate_group_capacity($pdo, $groupId, $members);
            $insert = $pdo->prepare(
                'INSERT INTO pru_ptt_group_members (id_group, id_pru, blocked, left_at)
                 VALUES (:group_id, :id_pru, 0, NULL)
                 ON DUPLICATE KEY UPDATE blocked = 0, left_at = NULL, joined_at = NOW()'
            );
            foreach ($members as $member) {
                $member = trim($member);
                if ($member === '' || $member === $idPru) {
                    continue;
                }
                pigeon_chat_require_contact($pdo, $idPru, $member);
                $insert->execute([':group_id' => $groupId, ':id_pru' => $member]);
            }
            $pdo->commit();
            pigeon_chat_reply(['status' => 'success', 'action' => $action]);

        case 'leave_group':
        case 'block_group':
            $body = pigeon_chat_body();
            $groupId = (int)($body['group_id'] ?? 0);
            if ($groupId < 1 || !pigeon_chat_is_member($pdo, $groupId, $idPru, true)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Acesso ao grupo negado.']);
            }
            $pendingBeeps = [];
            $pdo->beginTransaction();
            if ($action === 'leave_group' || !empty($body['blocked'])) {
                $pendingQuery = $pdo->prepare(
                    'SELECT d.id_beep FROM pru_ptt_group_deliveries d
                     JOIN pru_ptt_group_beeps b ON b.id = d.id_beep
                     WHERE b.id_group = :group_id AND d.id_pru_to = :id_pru AND d.heard_at IS NULL'
                );
                $pendingQuery->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
                $pendingBeeps = $pendingQuery->fetchAll(PDO::FETCH_COLUMN);
                $pdo->prepare(
                    'UPDATE pru_ptt_group_deliveries d
                     JOIN pru_ptt_group_beeps b ON b.id = d.id_beep
                     SET d.heard_at = NOW()
                     WHERE b.id_group = :group_id AND d.id_pru_to = :id_pru AND d.heard_at IS NULL'
                )->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
            }
            if ($action === 'leave_group') {
                $pdo->prepare(
                    'UPDATE pru_ptt_group_members SET left_at = NOW()
                     WHERE id_group = :group_id AND id_pru = :id_pru'
                )->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
            } else {
                $pdo->prepare(
                    'UPDATE pru_ptt_group_members SET blocked = :blocked
                     WHERE id_group = :group_id AND id_pru = :id_pru AND left_at IS NULL'
                )->execute([
                    ':blocked' => !empty($body['blocked']) ? 1 : 0,
                    ':group_id' => $groupId,
                    ':id_pru' => $idPru,
                ]);
            }
            $pdo->commit();
            pigeon_chat_cleanup_complete_beeps($pdo, $groupId, $pendingBeeps);
            pigeon_chat_reply(['status' => 'success', 'action' => $action]);

        case 'send_group_ptt':
            $body = pigeon_chat_body();
            $groupId = (int)($body['group_id'] ?? 0);
            if ($groupId < 1 || !pigeon_chat_is_member($pdo, $groupId, $idPru)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Acesso ao grupo negado ou grupo bloqueado.']);
            }
            $pdo->beginTransaction();
            $memberLock = $pdo->prepare(
                'SELECT id_pru FROM pru_ptt_group_members
                 WHERE id_group = :group_id AND id_pru = :id_pru
                   AND left_at IS NULL AND blocked = 0
                 FOR UPDATE'
            );
            $memberLock->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
            if (!$memberLock->fetchColumn()) {
                $pdo->rollBack();
                pigeon_chat_reply([
                    'status' => 'error',
                    'code' => 'PRU_403',
                    'message' => 'Acesso ao grupo negado ou grupo bloqueado.',
                ]);
            }
            $recentPtt = $pdo->prepare(
                'SELECT created_at FROM pru_ptt_group_beeps
                 WHERE id_group = :group_id AND id_pru_from = :id_pru
                   AND created_at > DATE_SUB(NOW(), INTERVAL 5 SECOND)
                 ORDER BY created_at DESC LIMIT 1'
            );
            $recentPtt->execute([':group_id' => $groupId, ':id_pru' => $idPru]);
            if ($recentPtt->fetchColumn()) {
                $pdo->rollBack();
                pigeon_chat_reply([
                    'status' => 'error',
                    'code' => 'PRU_429',
                    'message' => 'Aguarde 5 segundos entre envios de PTT neste grupo.',
                ]);
            }
            $fileUrl = pigeon_chat_write_upload(
                (string)($body['audio'] ?? ''),
                'audio',
                strtolower((string)($body['audio_mime'] ?? ''))
            );
            if ($fileUrl === null) {
                $pdo->rollBack();
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_413', 'message' => 'Audio invalido ou acima de 5 MB.']);
            }
            $pdo->prepare(
                'INSERT INTO pru_ptt_group_beeps (id_group, id_pru_from, file_url)
                 VALUES (:group_id, :id_pru, :file_url)'
            )->execute([':group_id' => $groupId, ':id_pru' => $idPru, ':file_url' => $fileUrl]);
            $beepId = (int)$pdo->lastInsertId();
            $pdo->prepare(
                'INSERT INTO pru_ptt_group_deliveries (id_beep, id_pru_to)
                 SELECT :beep_id, id_pru FROM pru_ptt_group_members
                 WHERE id_group = :group_id AND left_at IS NULL AND blocked = 0'
            )->execute([':beep_id' => $beepId, ':group_id' => $groupId]);
            $pdo->commit();
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'id_beep' => $beepId]);

        case 'next_group_ptt':
            $groupId = (int)($_REQUEST['group_id'] ?? 0);
            if ($groupId < 1 || !pigeon_chat_is_member($pdo, $groupId, $idPru)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Acesso ao grupo negado ou grupo bloqueado.']);
            }
            $stmt = $pdo->prepare(
                "SELECT b.id, b.id_group AS group_id, b.id_pru_from,
                        b.file_url, DATE_FORMAT(b.created_at, '%Y-%m-%d %H:%i:%s') AS created_at,
                        b.id_pru_from AS sender_name
                 FROM pru_ptt_group_beeps b
                 JOIN pru_ptt_group_deliveries d ON d.id_beep = b.id AND d.id_pru_to = :id_pru
                 WHERE b.id_group = :group_id AND d.heard_at IS NULL
                 ORDER BY b.id ASC LIMIT 1"
            );
            $stmt->execute([':id_pru' => $idPru, ':group_id' => $groupId]);
            pigeon_chat_reply(['status' => 'success', 'action' => $action, 'data' => $stmt->fetch(PDO::FETCH_ASSOC) ?: null]);

        case 'ack_group_ptt':
            $body = pigeon_chat_body();
            $groupId = (int)($body['group_id'] ?? 0);
            $beepId = (int)($body['beep_id'] ?? 0);
            if ($groupId < 1 || $beepId < 1 || !pigeon_chat_is_member($pdo, $groupId, $idPru, true)) {
                pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Acesso ao PTT negado.']);
            }
            $pdo->beginTransaction();
            $pdo->prepare(
                'UPDATE pru_ptt_group_deliveries d
                 JOIN pru_ptt_group_beeps b ON b.id = d.id_beep
                 SET d.heard_at = NOW()
                 WHERE d.id_beep = :beep_id AND d.id_pru_to = :id_pru AND b.id_group = :group_id'
            )->execute([':beep_id' => $beepId, ':id_pru' => $idPru, ':group_id' => $groupId]);
            $pdo->commit();
            pigeon_chat_cleanup_complete_beeps($pdo, $groupId, [$beepId]);
            pigeon_chat_reply(['status' => 'success', 'action' => $action]);
    }
} catch (Throwable $error) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    error_log('[PigeonChat] ' . $error->getMessage());
    if ($error instanceof RuntimeException) {
        pigeon_chat_reply([
            'status' => 'error',
            'code' => 'PRU_400',
            'message' => $error->getMessage(),
        ]);
    }
    pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_500', 'message' => 'Erro ao processar o chat Pigeon.']);
}

pigeon_chat_reply(['status' => 'error', 'code' => 'PRU_404', 'message' => 'Acao nao cadastrada.']);
