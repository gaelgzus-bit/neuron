<?php
/**
 * Inasx — Login de módulo e actions de cache
 * Caminho: /f/i1319.php
 *
 * Actions: status | login | get_inasx_snapshot | submit_inx_ext | record_inx_mine |
 *          resolve_id_inx | create_fm_order | get_fm_order
 *
 * create_fm_order: compra do FreeMarket (objah). Grava, numa transação:
 *   - fm_order.extid = fm-... (o Job FreeMarket lê extid, não fm_ext)
 *   - moneyorder.extid = mt-... type=custody direction=out bucket=proof
 *     counterparty=ENXCUSTODY01 (o MoneyTrail tira do comprador e põe em custódia)
 * O comprador é SEMPRE o id_pub da sessão. Vendedor e preço vêm do banco.
 * O Job FreeMarket, depois que o rastro mt-... existe na Dataniverse, sela o
 * obj.ah e gera o release (custódia → vendedor) e a fee.
 * submit_inx_ext só mexe em inx_ext/inx_urons. Não abre fm_order nem moneyorder.
 */

header('Access-Control-Allow-Origin: https://enxos.online');
header('Access-Control-Allow-Credentials: true');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
header('Content-Type: application/json; charset=utf-8');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    exit(0);
}

function i1319Json(array $payload, int $statusCode = 200): void
{
    $ok = ($payload['success'] ?? null) === true || ($payload['online'] ?? null) === true;
    if (!$ok) {
        i1319Debug([
            'step'    => 'response',
            'http'    => $statusCode,
            'action'  => $_POST['action'] ?? $_GET['action'] ?? null,
            'message' => $payload['message'] ?? null,
            'error'   => $payload['error'] ?? null,
            'line'    => $payload['line'] ?? null,
            'file'    => $payload['file'] ?? null,
        ]);
    }
    http_response_code($statusCode);
    echo json_encode($payload, JSON_UNESCAPED_UNICODE);
    exit;
}

function i1319Debug(array $entry): void
{
    $entry['ts'] = $entry['ts'] ?? date('c');
    $paths = [
        __DIR__ . '/i1319_debug.json',
        __DIR__ . '/../../logs/i1319_debug.json',
    ];

    foreach ($paths as $debugFile) {
        $debugDir = dirname($debugFile);
        if (!is_dir($debugDir)) {
            @mkdir($debugDir, 0755, true);
        }
        if (!is_dir($debugDir) || !is_writable($debugDir)) {
            continue;
        }

        $list = [];
        if (is_file($debugFile)) {
            $decoded = json_decode((string) @file_get_contents($debugFile), true);
            if (is_array($decoded)) {
                $list = $decoded;
            }
        }

        $list[] = $entry;
        if (count($list) > 80) {
            $list = array_slice($list, -80);
        }

        @file_put_contents(
            $debugFile,
            json_encode($list, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE),
            LOCK_EX
        );
    }
}

function i1319AsRows($result): array
{
    if (!is_array($result) || $result === []) {
        return [];
    }
    if (array_is_list($result)) {
        return $result;
    }
    return [$result];
}

function i1319ResolveSessionIds(EnxDB $db): array
{
    $pubId  = trim((string) ($_SESSION['inx_user'] ?? $_SESSION['id_pub'] ?? ''));
    $idInx  = trim((string) ($_SESSION['inx_id_inx'] ?? $_SESSION['id_inasx'] ?? ''));
    $authOk = ($_SESSION['inx_auth_level'] ?? '') === 'module_verified';

    if (!$authOk && $pubId === '' && $idInx === '') {
        i1319Json([
            'success' => false,
            'message' => 'Sessão do Inasx ausente. Faça login novamente.',
        ], 401);
    }

    if ($idInx === '' && $pubId !== '') {
        $rows = i1319AsRows($db->select(
            'SELECT id_inx FROM enx_nation WHERE id_pub = :pub LIMIT 1',
            ['pub' => $pubId]
        ));
        $idInx = trim((string) ($rows[0]['id_inx'] ?? ''));
    }

    if ($pubId === '' && $idInx !== '') {
        $rows = i1319AsRows($db->select(
            'SELECT id_pub FROM enx_nation WHERE id_inx = :inx LIMIT 1',
            ['inx' => $idInx]
        ));
        $pubId = trim((string) ($rows[0]['id_pub'] ?? ''));
    }

    if ($idInx === '') {
        i1319Json([
            'success' => false,
            'message' => 'Identificador id_inx não encontrado na sessão.',
        ], 401);
    }

    return [
        'id_pub'   => $pubId,
        'id_inasx' => $idInx,
    ];
}

function i1319HandleGetSnapshot(PDO $pdo, array $sessionIds): void
{
    $idInasx = $sessionIds['id_inasx'];
    $idPub   = $sessionIds['id_pub'];

    $stmtUron = $pdo->prepare(
        'SELECT id, id_inasx, id_pub, inx, stamp, flags, keywords, created_at, updated_at
         FROM inx_urons
         WHERE id_inasx = :id_inasx
         LIMIT 1'
    );
    $stmtUron->execute([':id_inasx' => $idInasx]);
    $uron = $stmtUron->fetch(PDO::FETCH_ASSOC);

    if (!$uron && $idPub !== '') {
        $stmtUronPub = $pdo->prepare(
            'SELECT id, id_inasx, id_pub, inx, stamp, flags, keywords, created_at, updated_at
             FROM inx_urons
             WHERE id_pub = :id_pub
             LIMIT 1'
        );
        $stmtUronPub->execute([':id_pub' => $idPub]);
        $uron = $stmtUronPub->fetch(PDO::FETCH_ASSOC);
    }

    $effectiveIdInasx = $uron && !empty($uron['id_inasx'])
        ? (string) $uron['id_inasx']
        : $idInasx;

    $stmtMetrics = $pdo->query(
        'SELECT id, emitted_proof, emitted_reserve, burned, supply, moved, cap_units, updated_at
         FROM inx_metrics
         ORDER BY id ASC
         LIMIT 1'
    );
    $metrics = $stmtMetrics ? $stmtMetrics->fetch(PDO::FETCH_ASSOC) : false;

    $stmtExt = $pdo->prepare(
    'SELECT id, owner_id, tx_type, amount, peer_id, tx_id, timestamp, created_at
     FROM inx_ext
     WHERE owner_id = :owner_id OR peer_id = :peer_id
     ORDER BY id DESC
     LIMIT 100'
    );
    $stmtExt->execute([
    ':owner_id' => $effectiveIdInasx,
    ':peer_id'  => $effectiveIdInasx,
    ]);
    $ext = $stmtExt->fetchAll(PDO::FETCH_ASSOC);

    $stmtMine = $pdo->prepare(
        'SELECT id, target_id, action_hash, client_seed, reward, status, created_at
         FROM inx_mine
         WHERE target_id = :id_inasx
         ORDER BY id DESC
         LIMIT 100'
    );
    $stmtMine->execute([':id_inasx' => $effectiveIdInasx]);
    $mine = $stmtMine->fetchAll(PDO::FETCH_ASSOC);

    i1319Json([
        'success' => true,
        'uron'    => $uron ?: null,
        'metrics' => $metrics ?: null,
        'ext'     => $ext,
        'mine'    => $mine,
    ]);
}

function i1319HandleSubmitExt(PDO $pdo, array $sessionIds): void
{
    $sessionIdInasx = $sessionIds['id_inasx'];
    $idInasx        = trim((string) ($_POST['id_inasx'] ?? $sessionIdInasx));
    $peerId         = trim((string) ($_POST['peer_id'] ?? ''));
    $amountRaw      = trim((string) ($_POST['amount'] ?? ''));
    $txType         = trim((string) ($_POST['tx_type'] ?? 'transfer'));

    if ($idInasx === '' || $peerId === '' || $amountRaw === '') {
        i1319Json([
            'success' => false,
            'message' => 'Campos id_inasx, peer_id e amount são obrigatórios.',
        ], 400);
    }

    if ($idInasx !== $sessionIdInasx) {
        i1319Json([
            'success' => false,
            'message' => 'id_inasx não corresponde à sessão autenticada.',
        ], 403);
    }

    if (!is_numeric($amountRaw) || (float) $amountRaw <= 0) {
        i1319Json([
            'success' => false,
            'message' => 'Valor amount deve ser numérico e maior que zero.',
        ], 400);
    }

    $amountDec18 = number_format((float) $amountRaw, 6, '.', '');
    $amountDec20 = number_format((float) $amountRaw, 8, '.', '');
    $nowTs       = time();
    $txId        = (int) ($nowTs . random_int(100, 999));

    $pdo->beginTransaction();
    try {
        $stmtSender = $pdo->prepare(
            'SELECT id_inasx, inx FROM inx_urons WHERE id_inasx = :id_inasx FOR UPDATE'
        );
        $stmtSender->execute([':id_inasx' => $idInasx]);
        $sender = $stmtSender->fetch(PDO::FETCH_ASSOC);

        if (!$sender) {
            $pdo->rollBack();
            i1319Json([
                'success' => false,
                'message' => 'Conta de origem não encontrada em inx_urons.',
            ], 404);
        }

        if ((float) $sender['inx'] < (float) $amountDec20) {
            $pdo->rollBack();
            i1319Json([
                'success' => false,
                'message' => 'Saldo INX insuficiente para a operação.',
            ], 422);
        }

        $stmtDebit = $pdo->prepare(
            'UPDATE inx_urons
             SET inx = inx - :amount
             WHERE id_inasx = :id_inasx'
        );
        $stmtDebit->execute([
            ':amount'   => $amountDec20,
            ':id_inasx' => $idInasx,
        ]);

        if ($txType !== 'burn') {
            $stmtReceiver = $pdo->prepare(
                'SELECT id_inasx FROM inx_urons WHERE id_inasx = :peer_id FOR UPDATE'
            );
            $stmtReceiver->execute([':peer_id' => $peerId]);
            if ($stmtReceiver->fetch(PDO::FETCH_ASSOC)) {
                $stmtCredit = $pdo->prepare(
                    'UPDATE inx_urons
                     SET inx = inx + :amount
                     WHERE id_inasx = :peer_id'
                );
                $stmtCredit->execute([
                    ':amount'  => $amountDec20,
                    ':peer_id' => $peerId,
                ]);
            }
        }

        $stmtExt = $pdo->prepare(
            'INSERT INTO inx_ext
                (owner_id, tx_type, amount, peer_id, tx_id, timestamp)
             VALUES
                (:owner_id, :tx_type, :amount, :peer_id, :tx_id, :timestamp)'
        );
        $stmtExt->execute([
            ':owner_id'  => $idInasx,
            ':tx_type'   => $txType !== '' ? $txType : 'transfer',
            ':amount'    => $amountDec18,
            ':peer_id'   => $peerId,
            ':tx_id'     => $txId,
            ':timestamp' => $nowTs,
        ]);

        $pdo->commit();

        i1319Json([
            'success' => true,
            'message' => 'Movimentação registrada com sucesso.',
            'tx_id'   => $txId,
        ]);
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $e;
    }
}

function i1319HandleRecordMine(PDO $pdo, array $sessionIds): void
{
    $sessionIdInasx = $sessionIds['id_inasx'];
    $targetId       = trim((string) ($_POST['target_id'] ?? $sessionIdInasx));
    $actionHash     = trim((string) ($_POST['action_hash'] ?? ''));
    $clientSeed     = trim((string) ($_POST['client_seed'] ?? ''));
    $rewardRaw      = trim((string) ($_POST['reward'] ?? '0'));
    $status         = trim((string) ($_POST['status'] ?? 'VALIDATED'));

    if ($targetId === '' || $actionHash === '' || $clientSeed === '') {
        i1319Json([
            'success' => false,
            'message' => 'Campos target_id, action_hash e client_seed são obrigatórios.',
        ], 400);
    }

    if ($targetId !== $sessionIdInasx) {
        i1319Json([
            'success' => false,
            'message' => 'target_id não corresponde à sessão autenticada.',
        ], 403);
    }

    if (!is_numeric($rewardRaw) || (float) $rewardRaw < 0) {
        i1319Json([
            'success' => false,
            'message' => 'Reward inválido.',
        ], 400);
    }

    $rewardDec20 = number_format((float) $rewardRaw, 8, '.', '');

    $pdo->beginTransaction();
    try {
        $stmtMine = $pdo->prepare(
            'INSERT INTO inx_mine
                (target_id, action_hash, client_seed, reward, status)
             VALUES
                (:target_id, :action_hash, :client_seed, :reward, :status)'
        );
        $stmtMine->execute([
            ':target_id'   => $targetId,
            ':action_hash' => $actionHash,
            ':client_seed' => $clientSeed,
            ':reward'      => $rewardDec20,
            ':status'      => $status !== '' ? $status : 'VALIDATED',
        ]);

        if ((float) $rewardDec20 > 0) {
            $stmtUron = $pdo->prepare(
                'UPDATE inx_urons
                 SET inx = inx + :reward
                 WHERE id_inasx = :target_id'
            );
            $stmtUron->execute([
                ':reward'    => $rewardDec20,
                ':target_id' => $targetId,
            ]);
        }

        $pdo->commit();

        i1319Json([
            'success' => true,
            'message' => 'Mineração registrada com sucesso.',
            'mine_id' => (int) $pdo->lastInsertId(),
        ]);
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $e;
    }
}

// -----------------------------------------------------------------------------
// FreeMarket: ordem de compra (fm_order + moneyorder)
// -----------------------------------------------------------------------------

// Casas decimais do INX (genesis: inx_unit = 0.000001). moneyorder.value é inteiro
// em unidades mínimas (1 INX = 10^6); inx_urons.inx é decimal em INX.
const I1319_INX_SCALE = 6;

/** "12,5" / "10$" / "0.000001" -> unidades inteiras (string). null = inválido. */
function i1319DecimalToUnits($raw, int $scale, bool $strict): ?string
{
    $s = preg_replace('/[^0-9.,]/', '', trim((string) $raw));
    $s = str_replace(',', '.', (string) $s);
    if ($s === '' || substr_count($s, '.') > 1) {
        return null;
    }
    if (!preg_match('/^(\d+)(?:\.(\d*))?$/', $s, $m)) {
        return null;
    }
    $whole = $m[1];
    $frac  = $m[2] ?? '';
    if (strlen($frac) > $scale) {
        // strict: casas além da escala precisam ser zero (preço); senão trunca (saldo).
        if ($strict && trim(substr($frac, $scale), '0') !== '') {
            return null;
        }
        $frac = substr($frac, 0, $scale);
    }
    $frac  = str_pad($frac, $scale, '0');
    $units = ltrim($whole . $frac, '0');
    return $units === '' ? '0' : $units;
}

/** Compara inteiros em string: -1, 0 ou 1. */
function i1319UnitsCmp(string $a, string $b): int
{
    $a = ltrim($a, '0');
    $b = ltrim($b, '0');
    if (strlen($a) !== strlen($b)) {
        return strlen($a) < strlen($b) ? -1 : 1;
    }
    $c = strcmp($a, $b);
    return $c < 0 ? -1 : ($c > 0 ? 1 : 0);
}

/** content_json {"sale": true, "price": "10"} -> ['price' => '10'] ou null. */
function i1319SaleMeta($contentJson): ?array
{
    $raw = trim((string) $contentJson);
    if ($raw === '') {
        return null;
    }
    $j = json_decode($raw, true);
    if (!is_array($j)) {
        return null;
    }
    $sale = strtolower(trim((string) ($j['sale'] ?? ($j['for_sale'] ?? ''))));
    if (!in_array($sale, ['1', 'true', 'yes', 'sim'], true)) {
        return null;
    }
    return ['price' => (string) ($j['price'] ?? '')];
}

function i1319FmFail(string $message, array $extra = []): void
{
    // 200 + success=false: o app só mostra a mensagem quando o HTTP é 200.
    i1319Json(array_merge(['success' => false, 'message' => $message], $extra));
}

function i1319TableExists(PDO $pdo, string $table): bool
{
    $stmt = $pdo->prepare(
        'SELECT 1 FROM information_schema.tables
         WHERE table_schema = DATABASE() AND table_name = :t LIMIT 1'
    );
    $stmt->execute(['t' => $table]);
    return (bool) $stmt->fetchColumn();
}

function i1319Columns(PDO $pdo, string $table): array
{
    $out = [];
    $safe = str_replace('`', '', $table);
    foreach ($pdo->query('SHOW COLUMNS FROM `' . $safe . '`')->fetchAll(PDO::FETCH_ASSOC) as $row) {
        $out[$row['Field']] = $row;
    }
    return $out;
}

function i1319EnsureFmOrderTable(PDO $pdo): void
{
    if (!i1319TableExists($pdo, 'fm_order')) {
        $pdo->exec(
            "CREATE TABLE fm_order (
                id           BIGINT       NOT NULL AUTO_INCREMENT,
                extid        VARCHAR(64)  NOT NULL,
                inasx_ext    VARCHAR(64)  NOT NULL,
                buyer        VARCHAR(12)  NOT NULL,
                seller       VARCHAR(12)  NOT NULL,
                idaction     VARCHAR(64)  NOT NULL,
                planted      VARCHAR(64)  NOT NULL DEFAULT '',
                kind         VARCHAR(16)  NOT NULL DEFAULT 'objah',
                value        VARCHAR(32)  NOT NULL,
				gift_post    VARCHAR(16) NULL DEFAULT NULL,
                deliver_to   VARCHAR(12)  DEFAULT NULL,
                fee_units    VARCHAR(32)  DEFAULT NULL,
                seller_units VARCHAR(32)  DEFAULT NULL,
                status       VARCHAR(16)  NOT NULL DEFAULT 'pending',
                log          VARCHAR(255) NOT NULL DEFAULT '',
                created_at   DATETIME     DEFAULT NULL,
                updated_at   DATETIME     DEFAULT NULL,
                PRIMARY KEY (id),
                UNIQUE KEY uq_extid (extid),
                UNIQUE KEY uq_inasx_ext (inasx_ext),
                KEY idx_status (status),
                KEY idx_idaction (idaction)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
        );
        return;
    }

    $cols = i1319Columns($pdo, 'fm_order');
    if (!isset($cols['extid'])) {
        $pdo->exec('ALTER TABLE fm_order ADD COLUMN extid VARCHAR(64) NULL AFTER id');
        if (isset($cols['fm_ext'])) {
            $pdo->exec("UPDATE fm_order SET extid = fm_ext WHERE extid IS NULL OR extid = ''");
        }
        $pdo->exec('ALTER TABLE fm_order MODIFY extid VARCHAR(64) NOT NULL');
        try {
            $pdo->exec('ALTER TABLE fm_order ADD UNIQUE KEY uq_extid (extid)');
        } catch (Throwable $e) {
            error_log('[i1319] uq_extid: ' . $e->getMessage());
        }
        $cols['extid'] = true;
    }
    if (!isset($cols['fee_units'])) {
        $pdo->exec('ALTER TABLE fm_order ADD COLUMN fee_units VARCHAR(32) NULL');
    }
    if (!isset($cols['seller_units'])) {
        $pdo->exec('ALTER TABLE fm_order ADD COLUMN seller_units VARCHAR(32) NULL');
    }
    if (!isset($cols['planted'])) {
        $pdo->exec("ALTER TABLE fm_order ADD COLUMN planted VARCHAR(64) NOT NULL DEFAULT ''");
    }
    if (!isset($cols['deliver_to'])) {
        $pdo->exec('ALTER TABLE fm_order ADD COLUMN deliver_to VARCHAR(12) NULL');
    }
	if (!isset($cols['gift_post'])) {
    $pdo->exec('ALTER TABLE fm_order ADD COLUMN gift_post VARCHAR(16) NULL DEFAULT NULL');
} elseif (strtoupper((string) ($cols['gift_post']['Null'] ?? '')) === 'NO') {
    $pdo->exec('ALTER TABLE fm_order MODIFY gift_post VARCHAR(16) NULL DEFAULT NULL');
	}
}

function i1319EnsureMoneyOrder(PDO $pdo): void
{
    if (!i1319TableExists($pdo, 'moneyorder')) {
        $pdo->exec(
            "CREATE TABLE moneyorder (
                id           INT          NOT NULL AUTO_INCREMENT,
                extid        VARCHAR(64)  NOT NULL,
                id_pub       VARCHAR(12)  NOT NULL,
                id_inx       VARCHAR(32)  DEFAULT NULL,
                counterparty VARCHAR(12)  DEFAULT NULL,
                value        VARCHAR(24)  NOT NULL,
                direction    VARCHAR(8)   NOT NULL DEFAULT 'out',
                type         VARCHAR(16)  NOT NULL,
                bucket       VARCHAR(16)  NOT NULL DEFAULT 'proof',
                ref          VARCHAR(64)  DEFAULT NULL,
                status       VARCHAR(16)  NOT NULL DEFAULT 'pending',
                log          VARCHAR(120) DEFAULT NULL,
                created_at   TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
                PRIMARY KEY (id),
                UNIQUE KEY extid (extid),
                KEY status (status)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci"
        );
        return;
    }

    $cols = i1319Columns($pdo, 'moneyorder');
    $idInx = (string) ($cols['id_inx']['Type'] ?? '');
    if ($idInx !== '' && preg_match('/varchar\((\d+)\)/i', $idInx, $m) && (int) $m[1] < 32) {
        $pdo->exec('ALTER TABLE moneyorder MODIFY id_inx VARCHAR(32) NULL');
    }
    $type = strtolower((string) ($cols['type']['Type'] ?? ''));
    if (str_starts_with($type, 'enum') && !str_contains($type, 'custody')) {
        $pdo->exec('ALTER TABLE moneyorder MODIFY type VARCHAR(16) NOT NULL');
    }
    $bucket = strtolower((string) ($cols['bucket']['Type'] ?? ''));
    if (str_starts_with($bucket, 'enum')) {
        $pdo->exec("ALTER TABLE moneyorder MODIFY bucket VARCHAR(16) NOT NULL DEFAULT 'proof'");
    }
    $ext = (string) ($cols['extid']['Type'] ?? '');
    if (preg_match('/varchar\((\d+)\)/i', $ext, $m) && (int) $m[1] < 64) {
        $pdo->exec('ALTER TABLE moneyorder MODIFY extid VARCHAR(64) NOT NULL');
    }
}
/**
 * Lê o id do post do presente. Aceita gift_post e nomes alternativos,
 * em POST (form) ou corpo JSON. Retorna int > 0, ou null se não veio.
 */
function i1319ReadGiftPost(): ?int
{
    $keys = ['gift_post', 'id_post', 'post_id', 'giftPost', 'idPost'];
    $sources = [$_POST];

    $ct = (string) ($_SERVER['CONTENT_TYPE'] ?? '');
    if (stripos($ct, 'application/json') !== false) {
        $body = json_decode((string) file_get_contents('php://input'), true);
        if (is_array($body)) {
            $sources[] = $body;
        }
    }

    foreach ($sources as $src) {
        foreach ($keys as $k) {
            if (!isset($src[$k])) {
                continue;
            }
            $v = trim((string) $src[$k]);
            if ($v === '') {
                continue;
            }
            if (!preg_match('/^\d{1,16}$/', $v) || (int) $v <= 0) {
                i1319FmFail('gift_post inválido (esperado o id numérico do post).');
            }
            return (int) $v;
        }
    }
    return null;
}

function i1319HandleCreateFmOrder(PDO $pdo, array $sessionIds): void
{
    $buyer    = trim((string) ($sessionIds['id_pub'] ?? ''));
    $buyerInx = trim((string) ($sessionIds['id_inasx'] ?? ''));

    $fmExt     = trim((string) ($_POST['fm_ext'] ?? ''));
    $inasxExt  = trim((string) ($_POST['inasx_ext'] ?? ''));
    $idaction  = trim((string) ($_POST['idaction'] ?? ''));
    $sellerArg = trim((string) ($_POST['seller'] ?? ''));
    $valueArg  = trim((string) ($_POST['value'] ?? $_POST['price'] ?? ''));
    $kind      = strtolower(trim((string) ($_POST['kind'] ?? 'objah')));
    $deliverTo = trim((string) ($_POST['deliver_to'] ?? $_POST['gift_owner'] ?? ''));
	$giftPost = i1319ReadGiftPost(); // null = compra normal, sem presente
    if ($kind === '') {
        $kind = 'objah';
    }
    if ($deliverTo !== '' && !preg_match('/^\d{12}$/', $deliverTo)) {
        i1319FmFail('deliver_to inválido. Use o id_pub de 12 dígitos do presenteado, ou deixe vazio.');
    }

    if ($buyer === '' || strlen($buyer) !== 12) {
        i1319FmFail('Sessão sem id_pub de 12 caracteres. Entre no Inasx de novo.');
    }
    if (!preg_match('/^fm-\d{6,20}$/', $fmExt)) {
        i1319FmFail('fm_ext inválido (esperado fm-<números>).');
    }
    if (!preg_match('/^mt-\d{6,20}$/', $inasxExt)) {
        i1319FmFail('inasx_ext inválido (esperado mt-<números>).');
    }
    if ($idaction === '' || strlen($idaction) > 64) {
        i1319FmFail('idaction ausente ou inválido.');
    }
    if ($kind !== 'objah') {
        i1319FmFail('kind não suportado: ' . substr($kind, 0, 16));
    }

    i1319EnsureFmOrderTable($pdo);
    i1319EnsureMoneyOrder($pdo);

    $fmCols = i1319Columns($pdo, 'fm_order');
    $moCols = i1319TableExists($pdo, 'moneyorder')
        ? i1319Columns($pdo, 'moneyorder')
        : [];
    $hasFmExt = isset($fmCols['fm_ext']);
    i1319Debug([
        'step'    => 'schema',
        'fm_cols' => array_keys($fmCols),
        'mo_cols' => array_keys($moCols),
        'buyer'   => $buyer,
        'id_inx'  => $buyerInx,
    ]);

    // Idempotência: o app pode repetir o mesmo fm-... sem duplicar a ordem.
    $stmtDup = $pdo->prepare(
        'SELECT buyer, seller, idaction, value, status, inasx_ext FROM fm_order WHERE extid = :fm LIMIT 1'
    );
    $stmtDup->execute(['fm' => $fmExt]);
    $dup = $stmtDup->fetch(PDO::FETCH_ASSOC);
    if ($dup) {
        if ((string) $dup['buyer'] !== $buyer) {
            i1319FmFail('fm_ext já usado por outra conta.');
        }
        i1319Json([
            'success'   => true,
            'message'   => 'Ordem já registrada.',
            'duplicate' => true,
            'fm_ext'    => $fmExt,
            'inasx_ext' => (string) $dup['inasx_ext'],
            'status'    => (string) $dup['status'],
            'idaction'  => (string) $dup['idaction'],
            'seller'    => (string) $dup['seller'],
            'value'     => (string) $dup['value'],
        ]);
    }

    $pdo->beginTransaction();
    try {
        // Trava o objeto: duas compras do mesmo obj.ah entram em fila.
        $stmtObj = $pdo->prepare(
            'SELECT idaction, owner, planted, executes, content_json
             FROM actionhash WHERE idaction = :id LIMIT 1 FOR UPDATE'
        );
        $stmtObj->execute(['id' => $idaction]);
        $obj = $stmtObj->fetch(PDO::FETCH_ASSOC);
        if (!$obj) {
            $pdo->rollBack();
            i1319FmFail('Objeto não encontrado.');
        }

        $seller = trim((string) $obj['owner']);
        if ($sellerArg !== '' && $sellerArg !== $seller) {
            $pdo->rollBack();
            i1319FmFail('O vendedor mudou. Atualize a loja.');
        }
        if ($seller === '' || strlen($seller) !== 12) {
            $pdo->rollBack();
            i1319FmFail('Objeto sem dono válido.');
        }
        if ($seller === $buyer) {
            $pdo->rollBack();
            i1319FmFail('Você não pode comprar o próprio objeto.');
        }

        $pending = strtolower(trim((string) ($obj['executes'] ?? '')));
        if ($pending !== '' && $pending !== 'none') {
            $pdo->rollBack();
            i1319FmFail('O objeto tem uma operação pendente. Tente depois.');
        }

        $meta = i1319SaleMeta($obj['content_json'] ?? '');
        if ($meta === null) {
            $pdo->rollBack();
            i1319FmFail('Objeto não está à venda.');
        }
        $priceUnits = i1319DecimalToUnits($meta['price'], I1319_INX_SCALE, true);
        if ($priceUnits === null || i1319UnitsCmp($priceUnits, '0') <= 0) {
            $pdo->rollBack();
            i1319FmFail('Preço do objeto inválido ou zerado.');
        }
        if ($valueArg !== '') {
            $argUnits = i1319DecimalToUnits($valueArg, I1319_INX_SCALE, true);
            if ($argUnits === null || i1319UnitsCmp($argUnits, $priceUnits) !== 0) {
                $pdo->rollBack();
                i1319FmFail('O preço mudou. Atualize a loja.');
            }
        }

        $stmtOther = $pdo->prepare(
            "SELECT extid FROM fm_order
             WHERE idaction = :id AND status = 'pending' AND extid <> :fm LIMIT 1"
        );
        $stmtOther->execute(['id' => $idaction, 'fm' => $fmExt]);
        if ($stmtOther->fetchColumn()) {
            $pdo->rollBack();
            i1319FmFail('Este objeto já tem uma compra em andamento.');
        }

        // Vendedor precisa ter conta Inasx para receber.
        $stmtSeller = $pdo->prepare('SELECT id_inasx FROM inx_urons WHERE id_pub = :p LIMIT 1');
        $stmtSeller->execute(['p' => $seller]);
        if (!$stmtSeller->fetchColumn()) {
            $pdo->rollBack();
            i1319FmFail('O vendedor não tem conta Inasx.');
        }

        // Saldo do comprador (trava a linha) menos o que já está reservado em
        // ordens pendentes de saída.
        $stmtBal = $pdo->prepare(
            'SELECT inx FROM inx_urons WHERE id_inasx = :id FOR UPDATE'
        );
        $stmtBal->execute(['id' => $buyerInx]);
        $balRaw = $stmtBal->fetchColumn();
        if ($balRaw === false) {
            $pdo->rollBack();
            i1319FmFail('Conta Inasx do comprador não encontrada.');
        }
        $balUnits = i1319DecimalToUnits($balRaw, I1319_INX_SCALE, false) ?? '0';

        $reserved = 0;
        $stmtRes = $pdo->prepare(
            "SELECT value FROM moneyorder
             WHERE id_pub = :p AND status = 'pending' AND direction = 'out'"
        );
        $stmtRes->execute(['p' => $buyer]);
        foreach ($stmtRes->fetchAll(PDO::FETCH_COLUMN) as $r) {
            $reserved += (int) $r;
        }
        $needUnits = (string) ((int) $priceUnits + $reserved);
        if (i1319UnitsCmp($balUnits, $needUnits) < 0) {
            $pdo->rollBack();
            i1319FmFail('Saldo INX insuficiente para esta compra.');
        }

        $planted = trim((string) ($obj['planted'] ?? ''));
        $recipient = $deliverTo !== '' ? $deliverTo : null;

        $fmSql = $hasFmExt
    ? "INSERT INTO fm_order
        (extid, fm_ext, inasx_ext, buyer, seller, idaction, planted, kind, value, gift_post, deliver_to, status, log, created_at, updated_at)
       VALUES
        (:fm, :fm2, :mt, :buyer, :seller, :idaction, :planted, :kind, :value, :gift, :deliver, 'pending', '', NOW(), NOW())"
    : "INSERT INTO fm_order
        (extid, inasx_ext, buyer, seller, idaction, planted, kind, value, gift_post, deliver_to, status, log, created_at, updated_at)
       VALUES
        (:fm, :mt, :buyer, :seller, :idaction, :planted, :kind, :value, :gift, :deliver, 'pending', '', NOW(), NOW())";
        $stmtFm = $pdo->prepare($fmSql);
        $fmParams = [
            'fm'       => $fmExt,
            'mt'       => $inasxExt,
            'buyer'    => $buyer,
            'seller'   => $seller,
            'idaction' => $idaction,
            'planted'  => $planted,
            'kind'     => $kind,
            'value'    => $priceUnits,
			'deliver'  => $recipient,
            'gift'     => $giftPost !== null ? (string) $giftPost : null,
			
        ];
        if ($hasFmExt) {
            $fmParams['fm2'] = $fmExt;
        }
        $stmtFm->execute($fmParams);
        $fmId = (int) $pdo->lastInsertId();

        // Custódia: o MoneyTrail debita o comprador e credita ENXCUSTODY01.
        // O FreeMarket só então faz o release ao vendedor e a fee.
        $stmtMo = $pdo->prepare(
            "INSERT INTO moneyorder
                (extid, id_pub, id_inx, counterparty, value, direction, type, bucket, ref, status, log)
             VALUES
                (:extid, :id_pub, :id_inx, :cp, :value, 'out', 'custody', 'proof', :ref, 'pending', '')"
        );
        $stmtMo->execute([
            'extid'  => $inasxExt,
            'id_pub' => $buyer,
            'id_inx' => $buyerInx,
            'cp'     => 'ENXCUSTODY01',
            'value'  => $priceUnits,
            'ref'    => $idaction,
        ]);
        $moId = (int) $pdo->lastInsertId();

        $pdo->commit();

        i1319Debug([
            'step'       => 'committed',
            'fm_id'      => $fmId,
            'mo_id'      => $moId,
            'fm_ext'     => $fmExt,
            'inasx_ext'  => $inasxExt,
            'buyer'      => $buyer,
            'seller'     => $seller,
            'idaction'   => $idaction,
            'value'      => $priceUnits,
            'mo_type'    => 'custody',
            'mo_bucket'  => 'proof',
        ]);

        i1319Json([
            'success'   => true,
            'message'   => 'Ordem registrada. O Job finaliza em instantes.',
            'fm_ext'    => $fmExt,
            'inasx_ext' => $inasxExt,
            'status'    => 'pending',
            'idaction'  => $idaction,
            'seller'    => $seller,
            'buyer'     => $buyer,
            'value'     => $priceUnits,
        ]);
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $e;
    }
}

/** Estado da compra para o app (comprador ou vendedor da ordem). */
function i1319HandleGetFmOrder(PDO $pdo, array $sessionIds): void
{
    $me    = trim((string) ($sessionIds['id_pub'] ?? ''));
    $fmExt = trim((string) ($_POST['fm_ext'] ?? $_GET['fm_ext'] ?? ''));
    if (!preg_match('/^fm-\d{6,20}$/', $fmExt)) {
        i1319FmFail('fm_ext inválido (esperado fm-<números>).');
    }

    i1319EnsureFmOrderTable($pdo);
    $stmt = $pdo->prepare(
        'SELECT extid, inasx_ext, buyer, seller, idaction, planted, kind, value, gift_post, deliver_to, status, log, created_at, updated_at
 FROM fm_order
 WHERE extid = :fm AND (buyer = :me OR seller = :me2) LIMIT 1'
    );
    $stmt->execute(['fm' => $fmExt, 'me' => $me, 'me2' => $me]);
    $row = $stmt->fetch(PDO::FETCH_ASSOC);
    if (!$row) {
        i1319FmFail('Ordem não encontrada.');
    }
    $row['fm_ext'] = (string) ($row['extid'] ?? '');

    i1319Json(['success' => true, 'order' => $row]);
}


try {
    defined('TTS') || define('TTS', true);

    // Path igual ao AH que já funcionou no teu host
    require_once __DIR__ . '/../../tts/s/sdu1730.php';

    $domain = '.enxos.online';
    if (session_status() === PHP_SESSION_NONE) {
        session_set_cookie_params(0, '/', $domain, true, true);
        session_start();
    }

    $db  = EnxDB::getInstance();
    $pdo = $db->getConnection();

    $acao = trim((string) ($_POST['action'] ?? $_GET['action'] ?? 'status'));

    i1319Debug([
        'step'        => 'request',
        'method'      => $_SERVER['REQUEST_METHOD'] ?? '',
        'uri'         => $_SERVER['REQUEST_URI'] ?? '',
        'action'      => $acao,
        'post_keys'   => array_keys($_POST),
        'fm_ext'      => $_POST['fm_ext'] ?? null,
        'inasx_ext'   => $_POST['inasx_ext'] ?? null,
        'idaction'    => $_POST['idaction'] ?? null,
        'seller'      => $_POST['seller'] ?? null,
        'value'       => $_POST['value'] ?? ($_POST['price'] ?? null),
        'kind'        => $_POST['kind'] ?? null,
        'tx_type'     => $_POST['tx_type'] ?? null,
        'session_pub' => $_SESSION['inx_user'] ?? ($_SESSION['id_pub'] ?? null),
        'session_ok'  => ($_SESSION['inx_auth_level'] ?? '') === 'module_verified',
    ]);

    if ($acao === 'debug_log') {
        $file = __DIR__ . '/i1319_debug.json';
        $raw = is_file($file) ? (string) file_get_contents($file) : '[]';
        http_response_code(200);
        echo $raw !== '' ? $raw : '[]';
        exit;
    }

    if ($acao === 'status') {
        i1319Json([
            'online'  => true,
            'message' => 'Database operante (Inasx)',
        ]);
    }

    if ($acao === 'login') {
        $pubId    = trim((string) ($_POST['id_pub'] ?? ''));
        $idInx    = trim((string) ($_POST['id_inx'] ?? ''));
        $password = trim((string) ($_POST['password'] ?? $_POST['pin'] ?? ''));

        $debugEntry = [
            'ts'      => date('c'),
            'ip'      => $_SERVER['REMOTE_ADDR'] ?? null,
            'id_pub'  => $pubId,
            'id_inx'  => $idInx,
            'pin_len' => strlen($password),
            'result'  => 'started',
            'message' => null,
        ];

        if ($password === '') {
            $debugEntry['result']  = 'denied';
            $debugEntry['message'] = 'password/pin vazio';
            i1319Debug($debugEntry);
            i1319Json(['success' => false, 'message' => 'Credenciais incompletas.']);
        }

        if ($pubId === '' && $idInx !== '') {
            $nation = i1319AsRows($db->select(
                'SELECT id_pub, id_inx FROM enx_nation WHERE id_inx = :inx LIMIT 1',
                ['inx' => $idInx]
            ));
            if ($nation === [] || empty($nation[0]['id_pub'])) {
                $debugEntry['result']  = 'denied';
                $debugEntry['message'] = 'id_inx não encontrado em enx_nation';
                i1319Debug($debugEntry);
                i1319Json(['success' => false, 'message' => 'Credenciais inválidas ou conta inativa.']);
            }
            $pubId = trim((string) $nation[0]['id_pub']);
            $debugEntry['id_pub_resolved'] = $pubId;
        }

        if ($pubId === '') {
            $debugEntry['result']  = 'denied';
            $debugEntry['message'] = 'id_pub vazio após resolve';
            i1319Debug($debugEntry);
            i1319Json(['success' => false, 'message' => 'Credenciais incompletas.']);
        }

        $user = i1319AsRows($db->select(
            'SELECT * FROM dll_ide WHERE id_pub = :pub AND password = :pwd AND stat = 1 LIMIT 1',
            ['pub' => $pubId, 'pwd' => $password]
        ));

        if ($user === []) {
            $debugEntry['result']  = 'denied';
            $debugEntry['message'] = 'dll_ide sem match';
            i1319Debug($debugEntry);
            i1319Json(['success' => false, 'message' => 'Credenciais inválidas ou conta inativa.']);
        }

        $inxRow = i1319AsRows($db->select(
            'SELECT id_inx FROM enx_nation WHERE id_pub = :pub LIMIT 1',
            ['pub' => $pubId]
        ));
        $resolvedInx = trim((string) ($inxRow[0]['id_inx'] ?? $idInx));

        $_SESSION['inx_user']       = $pubId;
        $_SESSION['inx_auth_level'] = 'module_verified';
        $_SESSION['inx_module']     = 'inasx';
        $_SESSION['inx_id_inx']     = $resolvedInx;

        $tokenPortao = base64_encode(json_encode([
            'id_pub'    => $pubId,
            'id_inx'    => $resolvedInx,
            'module'    => 'inasx',
            'timestamp' => time(),
        ]));

        $debugEntry['result']  = 'ok';
        $debugEntry['message'] = 'login autorizado';
        $debugEntry['id_inx']  = $resolvedInx;
        i1319Debug($debugEntry);

        i1319Json([
            'success' => true,
            'message' => 'Inasx liberado.',
            'id_pub'  => $pubId,
            'id_inx'  => $resolvedInx,
            'token'   => $tokenPortao,
        ]);
    }

    if (in_array($acao, [
    'get_inasx_snapshot',
    'submit_inx_ext',
    'record_inx_mine',
    'resolve_id_inx',
    'create_fm_order',
    'get_fm_order',
], true)) {
        $sessionIds = i1319ResolveSessionIds($db);

        if ($acao === 'get_inasx_snapshot') {
            i1319HandleGetSnapshot($pdo, $sessionIds);
        }
        if ($acao === 'submit_inx_ext') {
            i1319HandleSubmitExt($pdo, $sessionIds);
        }
        if ($acao === 'record_inx_mine') {
            i1319HandleRecordMine($pdo, $sessionIds);
        }
        if ($acao === 'create_fm_order') {
            i1319HandleCreateFmOrder($pdo, $sessionIds);
        }
        if ($acao === 'get_fm_order') {
            i1319HandleGetFmOrder($pdo, $sessionIds);
        }
		if ($acao === 'resolve_id_inx') {
    i1319ResolveSessionIds($db); // exige sessão

    $pubId = trim((string) ($_POST['id_pub'] ?? ''));
    if ($pubId === '') {
        i1319Json([
            'success' => false,
            'message' => 'id_pub obrigatório.',
        ], 400);
    }

    $rows = i1319AsRows($db->select(
        'SELECT id_inx FROM enx_nation WHERE id_pub = :pub LIMIT 1',
        ['pub' => $pubId]
    ));
    $idInx = trim((string) ($rows[0]['id_inx'] ?? ''));
    if ($idInx === '') {
        i1319Json([
            'success' => false,
            'message' => 'id_inx não encontrado para este id_pub.',
        ], 404);
    }

    i1319Json([
        'success' => true,
        'id_pub'  => $pubId,
        'id_inx'  => $idInx,
    ]);
		}
    }

    i1319Json(['success' => false, 'message' => 'Ação inválida.']);
} catch (Throwable $e) {
    i1319Json([
        'success' => false,
        'message' => 'Erro interno Inasx',
        'error'   => $e->getMessage(),
        'line'    => $e->getLine(),
        'file'    => basename($e->getFile()),
    ], 500);
}