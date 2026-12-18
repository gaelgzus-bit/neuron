# Avaliação: imagepixel e presente de obj.ah no Pigeon

## Escopo e conclusão

Esta avaliação examina o código atual do Pigeon, ActionHash, FreeMarket/Inasx e `orp_feed.php`. Ela não altera nem recomenda alterar a navegação entre módulos ou o refresh de conversas do Pigeon.

Há duas causas reproduzíveis que explicam falhas de imagem: o parser anterior aceitava somente 2.048 dígitos hexadecimais para os 1.024 índices, portanto rejeitava payloads codificados com um nibble por pixel; além disso, qualquer payload rejeitado era mostrado apenas como um retângulo cinza, sem indicar o motivo. Sem o payload completo que falhou em produção, não é possível afirmar que a primeira condição foi a causa daquele caso específico. O parser atual aceita índices de um nibble por pixel para paletas de até 16 cores e índices de um byte por pixel para paletas de até 256 cores.

Na transferência, o código chama duas operações remotas independentes: primeiro solicita `set_executes` ao ActionHash e depois grava o selo no Pigeon. Esse desenho não é atômico. Se a transferência for aceita e a gravação do selo falhar, o obj.ah pode mudar de owner sem aparecer como presente no post. A confirmação de que o endpoint remoto executou a operação como esperado depende de inspecionar a resposta e o estado real do `ah1319.php`.

## 1. Imagepixel

### Contrato esperado

O formato é `P{n}|palette|indices`: imagem de 32 × 32 (1.024 pixels), paleta com `n` cores e até 256 entradas. O exemplo `P8|...` é ilustrativo; o `8` indica oito cores, não um tamanho fixo para todas as imagens. Um exemplo truncado com reticências não é um payload de teste válido.

Para representar os índices:

- Se forem codificados como nibble, os índices usam um dígito hexadecimal por pixel (0 a 15); esse modo serve para paletas de até 16 cores.
- Dois dígitos hexadecimais por pixel representam índices de 0 a 255; são necessários quando a paleta pode ter até 256 cores.

### Causas identificadas

1. **Parser histórico incompatível com payloads compactados de paletas pequenas.** Antes do commit `2591fc9`, `PixelImage` exigia exatamente 2.048 dígitos nos índices. Um payload codificado com 1.024 nibbles — uma representação possível quando `n <= 16` — era rejeitado, embora tivesse 1.024 pixels válidos.
2. **Falha de parsing sem diagnóstico visível.** Antes deste ajuste, qualquer erro retornava `null` e o widget mostrava somente uma caixa cinza, tornando indistinguíveis payload ausente, formato não suportado, paleta inconsistente e índices inválidos. Agora, payload inválido gera log sem incluir os dados da imagem e um placeholder com tooltip; pixel ausente continua com o placeholder neutro.
3. **Campos ausentes ou com nome diferente antes do parser.** `ObjAhItem.fromCacheRow` procura `image_pixel`, `imagepixel`, `imagePixel` e `pixel`. `_loadObjAh` remove silenciosamente itens sem imagem. Se o endpoint retornar o pixel em outro campo ou estrutura, o objeto desaparece da seleção antes de ser renderizado.

### Estado atual e solução recomendada

O parser atual aceita `P1` a `P256`, exige que o número de cores no cabeçalho corresponda ao tamanho da paleta, valida 1.024 índices e rejeita índices fora da paleta. Para paletas maiores que 16, exige a forma de dois dígitos por índice. As cores `RRGGBB` são renderizadas opacas, inclusive `000000`.

Manter essas validações e adicionar testes unitários/widget com payloads completos para `P8` com 1.024 nibbles, `P8` com 2.048 dígitos, `P16`, `P17` e `P256` usando o índice `ff`; testar também cabeçalho/paleta incompatíveis, comprimento incorreto e índice maior que `n - 1`. Os fixtures devem vir de respostas reais completas do endpoint, sem reticências. Se o backend usar separadores, Base64 ou outra codificação de índices, adaptar o parser ao payload medido, não a um exemplo inferido.

Para facilitar suporte, registrar em modo de diagnóstico qual validação falhou (sem expor o pixel completo em logs) e diferenciar visualmente “sem imagem” de “imagem inválida”. Conferir no payload real de `list_actionhash` o nome e o nível do campo da imagem antes de alterar os aliases.

## 2. Transferência do obj.ah como presente

### Fluxo observado

1. `lib/modules/pigeon/pigeon_screen.dart` resolve o `id_pub` do autor e carrega `data` do inventário via `CacheActionHashRepository.fetchActionHashRows()`.
2. A seleção exige imagepixel, `transferable == true`, `used == false` e `executes` vazio ou `none`.
3. `CacheActionHashRepository.setExecutes()` envia `action=set_executes`, `idaction`, `executes=transation` e `new_owner`, usando a sessão do ActionHash.
4. Após resposta de sucesso, `_sealGift()` chama `gift_post` no Pigeon com `id_post`, `image_pixel`, `idaction` e `source=inventory`.
5. `orp_feed.php` grava o selo; o `idaction` tem índice único, de modo que nova tentativa pode ser recusada como duplicada.

O código do cliente corresponde ao contrato de `ah1319.php` previamente fornecido (`set_executes`/`transation`/`new_owner`). Esse PHP não está versionado neste repositório, então não é possível confirmar aqui o comportamento da instância implantada.

### Causas e riscos

1. **Não existe transação única entre transferência e selo.** A ordem atual é ActionHash primeiro, Pigeon depois. Se `gift_post` falhar por sessão, post inválido, duplicidade ou erro de rede, a transferência pode já ter sido solicitada. O app mostra erro, mas não desfaz nem reconcilia a transferência.
2. **Resposta aceita não equivale a estado final confirmado.** O cliente verifica HTTP 200 e `success == true`, mas não relê o inventário para confirmar owner/estado depois de `set_executes`. Se o endpoint marca uma operação pendente para um job posterior, a gravação do selo pode anteceder a transferência efetiva.
3. **A seleção depende de campos reais do endpoint.** `fetchActionHashRows()` espera listas em `data` e `store`. `ObjAhItem.fromCacheRow` lê o pixel apenas dos aliases conhecidos e interpreta `transferable` ausente como `false`. Um formato de resposta diferente pode esvaziar a grade ou tornar todos os itens inelegíveis.
4. **Validação de `idaction` antes de enviar a transferência.** Antes deste ajuste, a seleção do inventário filtrava pixel e estado, mas não rejeitava um `ObjAhItem` com `idaction` vazio, que era enviado ao endpoint. Agora a seleção exclui esse item e `setExecutes()` também rejeita um id vazio. A validação autoritativa continua sendo responsabilidade do servidor.
5. **Repetição pode não ser segura.** `orp_feed.php` define `UNIQUE KEY uniq_idaction (idaction)`. Se a primeira chamada de `gift_post` tiver sido gravada mas a resposta se perder, repetir pode gerar duplicidade; repetir a transferência sem consultar o estado também pode reaplicar uma operação já iniciada.
6. **O destinatário precisa ser resolvido e compatível.** A transferência exige um `new_owner` de 12 caracteres e bloqueia o próprio owner. O feed agora tenta resolver `id_pub_author`/`id_pub_autor`; ainda assim, ausência ou divergência entre `id_pru` e `id_pub` deve ser verificada no payload e no banco reais.

### Solução recomendada

**Preferível:** expor no backend uma operação idempotente para presentear que valide owner, elegibilidade e destinatário, transfira o obj.ah e grave o selo com uma chave de idempotência, retornando um estado final verificável. Uma transação só é possível se os dois efeitos estiverem sob controle transacional compatível; caso contrário, usar uma saga explícita.

**Se os endpoints precisarem continuar separados:**

1. Validar o contrato real da resposta de `list_actionhash` e testar que o app só oferece itens com `idaction` não vazio, transferíveis, livres, não usados e com pixel válido.
2. Correlacionar operações por `idaction` e tornar o endpoint idempotente; antes de repetir após timeout, consultar estado/registro existente.
3. Após `set_executes`, consultar o ActionHash até confirmar transferência concluída (ou erro definitivo), em vez de tratar apenas o aceite da requisição como conclusão.
4. Só então chamar `gift_post`. Se o selo falhar, manter um estado recuperável e oferecer retry apenas do selo, sem repetir a transferência.
5. Cobrir com testes os cenários: falha antes da transferência, transferência aceita mas pendente, falha/timeout no selo, resposta perdida após gravação, repetição e `idaction` já presente.

### Ajustes locais aplicados

- O parser diferencia imagem inválida de imagem ausente, informa a validação que falhou sem registrar o payload e tem cobertura para `P8` nibble/byte, `P16`, rejeição de nibble em `P17` e índice `ff` em `P256`, além de paleta/índices inválidos.
- A transferência do inventário exige `idaction` não vazio tanto na seleção quanto na camada de repositório.
- Falhas ao confirmar `set_executes` ou ao gravar o selo agora orientam verificar ActionHash/feed antes de repetir. Falha ao recarregar o feed após o selo é reportada como erro de atualização, sem sugerir que o selo falhou.
- A aplicação local ainda usa duas chamadas remotas; confirmação final da transferência, idempotência e recuperação automática dependem de suporte do backend e não foram simuladas no cliente.
- O feed mapeia o id público válido em `PigeonFeedPost.authorPubId`, priorizando `id_pub_author` e `id_pub_autor`; a resolução do destinatário usa esse valor antes de buscar fallbacks.
- `post_id` ausente, malformado, zero ou negativo agora vira indisponível (`null`) e não inicia compra/transferência. FreeMarket e Inasx também validam que presentes mantenham juntos destinatário e post válido, em vez de degradar silenciosamente para uma compra comum.
- A integração mais recente do ActionHash para presentes (`asGift`, `giftPost`, `giftSource`) é preservada; a transferência agora recebe o destinatário resolvido e exige `idaction` e `id_post` válidos antes do pedido.

O fluxo de compra tem risco semelhante: `lib/modules/inasx/inasx_screen.dart` volta ao Pigeon e sela o presente após `createFmOrder` retornar, embora a mensagem diga que o job finaliza depois. A confirmação do pedido não deve ser tratada como confirmação de pagamento/entrega; a gravação do selo deve ser ligada ao resultado final do job ou reconciliada por um estado verificável.

Esse retorno da compra não foi alterado nesta correção: embora exista `getFmOrder`, o repositório não define quais estados significam pagamento/entrega concluídos, e o backend Inasx correspondente não está versionado aqui. Bloquear ou adiar o retorno sem esse contrato poderia impedir presentes legítimos ou selá-los no estado errado.

## Verificações e limites

- Foram adicionados testes Flutter para `P8` em nibble/byte, `P16`, rejeição de nibble em `P17`, índice até 255 em `P256`, paleta/índices inválidos, distinção entre pixel inválido/ausente, rejeição de `idaction` vazio, mapeamento dos aliases de id_pub e rejeição de post id não positivo/incompleto. Eles não foram executados porque Flutter/Dart não estão instalados neste ambiente.
- A análise estática do código não confirma o conteúdo real retornado pelo `ah1319.php`, nem o estado do banco/worker de ActionHash e Inasx.
- O `orp_feed.php` local mostra que `gift_post` apenas grava o selo; ele não cobra nem transfere o objeto.
- Antes de fechar o diagnóstico de uma falha de produção, capturar uma resposta redigida de `list_actionhash`, a resposta de `set_executes`, a resposta de `gift_post` e o estado do `idaction` nos dois serviços. Remover cookies, PINs, tokens e outros dados secretos desses registros.
