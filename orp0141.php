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
$dtts      = $_REQUEST['dtts']      ?? null;
$id_friend = $_REQUEST['id_friend'] ?? null;

if (!$action || !$id_pru || !$dtts) {
    echo json_encode(['status' => 'error', 'code' => 'PRU_400', 'message' => 'Parametros ausentes (action, id_pru ou dtts).']);
    exit;
}

$id_pru_str    = (string)$id_pru;
$dtts_str      = (string)$dtts;
$id_friend_str = $id_friend ? (string)$id_friend : null;

$db  = EnxDB::getInstance();
$pdo = $db->getConnection();

// ── Validação TTS ─────────────────────────────────────────────────────────────
$validacao   = $db->select(
    "SELECT COUNT(*) as valido FROM pru_tts WHERE id_pub = :id_pru AND dtts = :dtts",
    [':id_pru' => $id_pru_str, ':dtts' => $dtts_str]
);
$tokenValido = isset($validacao[0]['valido']) && (int)$validacao[0]['valido'] > 0;

if (!$tokenValido) {
    echo json_encode(['status' => 'error', 'code' => 'PRU_403', 'message' => 'Token DTTS invalido ou sessao expirada.']);
    exit;
}

// ── Heartbeat: atualiza last seen ─────────────────────────────────────────────
$db->execute(
    "INSERT INTO pru_nnm (id_pru, id_pub, updated_at) VALUES (:pru, :pub, NOW())
     ON DUPLICATE KEY UPDATE updated_at = NOW()",
    [':pru' => $id_pru_str, ':pub' => $id_pru_str]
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
