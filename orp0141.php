<?php
/**
 * EnX OS / Pigeon — src/orp0141.php
 * Dispatcher principal. Faz bootstrap, auth e redireciona para o módulo certo.
 * Módulos:
 *   orp_mail.php  → contatos, mensagens legadas, perfil e status
 *   orp_chat.php  → mensagens multimídia e grupos PTT
 *   orp_feed.php  → feed, likes, reports, presentes
 */

header("Content-Type: application/json; charset=utf-8");
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type");

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { exit(0); }

function pigeon_write_error_log(array $entry): void
{
    $documentRoot = realpath((string)($_SERVER['DOCUMENT_ROOT'] ?? ''));
    if ($documentRoot === false || $documentRoot === DIRECTORY_SEPARATOR) {
        error_log('[Pigeon] Cannot determine a private directory for JSON diagnostics.');
        return;
    }

    $directory = dirname($documentRoot) . '/pigeon-private-logs';
    if (!is_dir($directory) && !@mkdir($directory, 0700, true) && !is_dir($directory)) {
        error_log('[Pigeon] Could not create the private JSON diagnostic directory.');
        return;
    }
    @chmod($directory, 0700);
    $path = $directory . '/pigeon-errors.json';
    $handle = @fopen($path, 'c+');
    if ($handle === false) {
        error_log('[Pigeon] Could not open the private JSON diagnostic log.');
        return;
    }

    $locked = false;
    try {
        if (!flock($handle, LOCK_EX)) {
            throw new RuntimeException('Could not lock the private JSON diagnostic log.');
        }
        $locked = true;
        if (!chmod($path, 0600)) {
            throw new RuntimeException('Could not restrict the diagnostic log permissions.');
        }
        rewind($handle);
        $contents = stream_get_contents($handle);
        if ($contents === false) {
            throw new RuntimeException('Could not read the diagnostic log.');
        }
        $entries = $contents === '' ? [] : json_decode($contents, true);
        if (!is_array($entries)) $entries = [];
        $entry['timestamp'] = gmdate('c');
        $entries[] = $entry;
        $json = json_encode(
            array_slice($entries, -100),
            JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE
        );
        if ($json === false || !ftruncate($handle, 0) || !rewind($handle)) {
            throw new RuntimeException('Could not prepare the diagnostic log for writing.');
        }
        $length = strlen($json);
        $written = 0;
        while ($written < $length) {
            $bytes = fwrite($handle, substr($json, $written));
            if ($bytes === false || $bytes === 0) {
                throw new RuntimeException('Could not write the diagnostic log.');
            }
            $written += $bytes;
        }
        if (!fflush($handle)) {
            throw new RuntimeException('Could not flush the diagnostic log.');
        }
    } catch (Throwable $e) {
        error_log('[Pigeon] JSON diagnostic log failed: ' . $e->getMessage());
    } finally {
        if ($locked) flock($handle, LOCK_UN);
        fclose($handle);
    }
}

defined('TTS') || define('TTS', true);

// ── Sessão ────────────────────────────────────────────────────────────────────
$domain = '.enxos.online';
session_set_cookie_params(0, '/', $domain, true, true);
if (session_status() === PHP_SESSION_NONE) { session_start(); }

// ── Dependências ──────────────────────────────────────────────────────────────
$caminho_relativo = __DIR__ . '/../../../../enxos.online/tts/s/sdu1730.php';
$caminho_absoluto = $_SERVER['DOCUMENT_ROOT'] . '/../../enxos.online/tts/s/sdu1730.php';

if (file_exists($caminho_relativo))      { require_once $caminho_relativo; }
elseif (file_exists($caminho_absoluto))  { require_once $caminho_absoluto; }
else {
    echo json_encode(['status' => 'error', 'code' => 'ENX_404', 'message' => 'sdu1730.php nao localizado.']);
    exit;
}

$baseTtsPath = file_exists(__DIR__ . '/../../../enxos.online/tts')
    ? __DIR__ . '/../../../enxos.online/tts'
    : (explode('pigeon.enxos.online', $_SERVER['DOCUMENT_ROOT'])[0] ?? '') . 'enxos.online/tts';

if (file_exists($baseTtsPath . '/a/p/geoip_decoder.php')) require_once $baseTtsPath . '/a/p/geoip_decoder.php';
if (file_exists($baseTtsPath . '/j/ap0215.php'))          require_once $baseTtsPath . '/j/ap0215.php';

// ── Parâmetros ────────────────────────────────────────────────────────────────
$action    = $_REQUEST['action']    ?? null;
$id_pru    = $_REQUEST['id_pru']    ?? null;
$id_pub    = $_REQUEST['id_pub']    ?? null;
$dtts      = $_REQUEST['dtts']      ?? null;
$id_friend = $_REQUEST['id_friend'] ?? null;

if (!$action || !$id_pru || !$dtts) {
    echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Parametros ausentes (action, id_pru ou dtts).']);
    exit;
}

$requested_id_pru_str = trim((string)$id_pru);
$requested_id_pub_str = trim((string)($id_pub ?? ''));
$dtts_str      = (string)$dtts;
$id_friend_str = $id_friend ? (string)$id_friend : null;

$db  = EnxDB::getInstance();
$pdo = $db->getConnection();

// ── Validação TTS ─────────────────────────────────────────────────────────────
$identity = null;
$identityLookupFailed = false;
try {
    $identityQuery = $pdo->prepare(
        'SELECT TRIM(id_pru) AS id_pru, TRIM(id_pub) AS id_pub
         FROM pru_nnm
         WHERE TRIM(id_pru) = TRIM(:requested_id_pru)
            OR TRIM(id_pub) = TRIM(:requested_id_pub)
         ORDER BY CASE
             WHEN TRIM(id_pru) = TRIM(:preferred_module_id) AND :prefer_module_id = 1 THEN 0
             WHEN TRIM(id_pub) = TRIM(:preferred_public_id)
                  AND TRIM(id_pru) <> TRIM(id_pub) THEN 1
             WHEN TRIM(id_pub) = TRIM(:preferred_public_id_exact) THEN 2
             ELSE 3
         END
         LIMIT 1'
    );
    $preferModuleId = $requested_id_pub_str !== ''
        || strlen($requested_id_pru_str) !== 12
        ? 1
        : 0;
    $identityQuery->execute([
        ':requested_id_pru' => $requested_id_pru_str,
        ':requested_id_pub' => $requested_id_pub_str !== ''
            ? $requested_id_pub_str
            : $requested_id_pru_str,
        ':preferred_module_id' => $requested_id_pru_str,
        ':prefer_module_id' => $preferModuleId,
        ':preferred_public_id' => $requested_id_pub_str !== ''
            ? $requested_id_pub_str
            : $requested_id_pru_str,
        ':preferred_public_id_exact' => $requested_id_pub_str !== ''
            ? $requested_id_pub_str
            : $requested_id_pru_str,
    ]);
    $identity = $identityQuery->fetch(PDO::FETCH_ASSOC) ?: null;
} catch (Throwable $e) {
    $identityLookupFailed = true;
    error_log('[PigeonIdentity] Could not resolve account mapping: ' . $e->getMessage());
    $identityDiagnostic = [
        'action' => (string)$action,
        'stage' => 'identity_lookup',
        'exception' => get_class($e),
        'detail' => substr($e->getMessage(), 0, 1000),
    ];
    if ($e instanceof PDOException) {
        $identityDiagnostic['sqlstate'] = (string)$e->getCode();
        if (isset($e->errorInfo[1])) {
            $identityDiagnostic['driver_code'] = (string)$e->errorInfo[1];
        }
    }
    pigeon_write_error_log($identityDiagnostic);
}

if ($identityLookupFailed) {
    echo json_encode([
        'status' => 'error',
        'code' => 'PRU_500',
        'message' => 'Não foi possível validar a identidade Pigeon.',
        'diagnostic' => [
            'action' => (string)$action,
            'stage' => 'identity_lookup',
            'type' => $identityDiagnostic['exception'] ?? 'Throwable',
            'sqlstate' => $identityDiagnostic['sqlstate'] ?? null,
            'driver_code' => $identityDiagnostic['driver_code'] ?? null,
        ],
    ]);
    exit;
}

if ($identity === null && $requested_id_pub_str === ''
    && strlen($requested_id_pru_str) === 12) {
    echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'ID público sem vínculo com uma conta Pigeon.']);
    exit;
}

if ($identity === null && $requested_id_pub_str !== '') {
    echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'A conta autenticada não possui vínculo Pigeon.']);
    exit;
}

$id_pru_str = trim((string)($identity['id_pru'] ?? $requested_id_pru_str));
$resolved_id_pub = trim((string)($identity['id_pub'] ?? ''));
$id_pub_str = $requested_id_pub_str !== ''
    ? $requested_id_pub_str
    : ($resolved_id_pub !== '' ? $resolved_id_pub : $requested_id_pru_str);

if ($requested_id_pub_str !== ''
    && ($resolved_id_pub !== $requested_id_pub_str
        || trim((string)($identity['id_pru'] ?? '')) !== $requested_id_pru_str)) {
    echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'A identidade Pigeon não corresponde à conta autenticada.']);
    exit;
}

$validacao = $db->select(
    "SELECT COUNT(*) as valido FROM pru_tts WHERE id_pub = :id_pub AND dtts = :dtts",
    [':id_pub' => $id_pub_str, ':dtts' => $dtts_str]
);
$tokenValido = isset($validacao[0]['valido']) && (int)$validacao[0]['valido'] > 0;

if (!$tokenValido && $id_pub_str !== $requested_id_pru_str) {
    $validacao = $db->select(
        "SELECT COUNT(*) as valido FROM pru_tts WHERE id_pub = :id_pub AND dtts = :dtts",
        [':id_pub' => $requested_id_pru_str, ':dtts' => $dtts_str]
    );
    $tokenValido = isset($validacao[0]['valido']) && (int)$validacao[0]['valido'] > 0;
}

if (!$tokenValido) {
    echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Token DTTS invalido ou sessao expirada.']);
    exit;
}

// ── Heartbeat: atualiza last seen ─────────────────────────────────────────────
$db->execute(
    "INSERT INTO pru_nnm (id_pru, id_pub, updated_at) VALUES (:pru, :pub, NOW())
     ON DUPLICATE KEY UPDATE updated_at = NOW()",
    [':pru' => $id_pru_str, ':pub' => $id_pub_str]
);

// ── Roteamento para módulos ───────────────────────────────────────────────────
$feedActions = ['get_feed', 'set_feed_scope', 'create_post', 'edit_post', 'delete_post', 'report_post', 'toggle_like', 'gift_post'];
$mailActions = ['add_contact', 'get_contacts', 'get_profile', 'update_profile', 'get_profile_full',
                'get_mails', 'delete_chat', 'rename_friend', 'get_status', 'send_mail',
                'send_beep', 'get_beeps', 'delete_beep',
                'get_pop_preference', 'set_pop_preference'];
$chatActions = ['get_inbox', 'get_messages', 'send_message', 'list_groups', 'create_group',
                'add_group_members', 'leave_group', 'block_group', 'send_group_ptt',
                'next_group_ptt', 'ack_group_ptt'];

$pigeonStage = 'dispatch';
try {
    if (in_array($action, $feedActions)) {
        require __DIR__ . '/orp_feed.php';
    } elseif (in_array($action, $mailActions)) {
        require __DIR__ . '/orp_mail.php';
    } elseif (in_array($action, $chatActions, true)) {
        define('PIGEON_CHAT_DISPATCHED', true);
        require __DIR__ . '/orp_chat.php';
    } else {
        echo json_encode(['status' => 'error', 'code' => 'PRU_404', 'message' => 'Acao nao cadastrada.']);
    }
} catch (Throwable $e) {
    error_log(
        '[PigeonDispatch] action=' . (string)$action
        . ' stage=' . $pigeonStage
        . ' failed: ' . $e->getMessage()
    );
    $diagnostic = [
        'action' => (string)$action,
        'stage' => $pigeonStage,
        'type' => get_class($e),
    ];
    if ($e instanceof PDOException) {
        $diagnostic['sqlstate'] = (string)$e->getCode();
        if (isset($e->errorInfo[1])) {
            $diagnostic['driver_code'] = (string)$e->errorInfo[1];
        }
    } elseif ($e->getCode() !== 0) {
        $diagnostic['code'] = (string)$e->getCode();
    }
    pigeon_write_error_log($diagnostic + [
        'detail' => substr($e->getMessage(), 0, 1000),
    ]);
    if (!headers_sent()) {
        http_response_code(500);
        header('Content-Type: application/json; charset=utf-8');
    }
    echo json_encode([
        'status' => 'error',
        'code' => 'PRU_500',
        'message' => 'Falha interna no Pigeon. Consulte o log do servidor.',
        'diagnostic' => $diagnostic,
    ]);
}
