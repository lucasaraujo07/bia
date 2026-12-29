# RCA — <título curto do incidente>

| Campo | Valor |
|---|---|
| Data do incidente | AAAA-MM-DD |
| Duração | HH:MM (início → normalização) |
| Severidade | SEV1 / SEV2 / SEV3 |
| Serviços afetados | ex.: service-bia (ECS), RDS bia |
| Autor | arquiteto-aws (Claude Code) — revisado por Lucas |
| Status | Rascunho / Revisado / Fechado |

## 1. Resumo executivo
Três a cinco linhas: o que aconteceu, impacto, causa raiz, como foi resolvido.

## 2. Impacto
- Usuários/sistemas afetados:
- Sintoma observado:
- Dados perdidos ou corrompidos: sim/não

## 3. Linha do tempo (America/Sao_Paulo)
| Horário | Evento | Fonte da evidência |
|---|---|---|
| HH:MM | Primeiro sintoma | CloudWatch Logs / eventos ECS |
| HH:MM | Detecção | |
| HH:MM | Mitigação | |
| HH:MM | Normalização | |

## 4. Análise
### 4.1 Gatilho
### 4.2 Causa raiz (5 Porquês)
1. Por quê?
2. Por quê?
3. Por quê?
4. Por quê?
5. Por quê? → **Causa raiz:**
### 4.3 Fatores contribuintes
### 4.4 O que funcionou bem

## 5. Evidências
Comandos executados e trechos relevantes das saídas (sem segredos).

```bash
# comando
# saída resumida
```

## 6. Diagrama do ponto de falha
```mermaid
flowchart LR
  A[Origem] --> B[Componente que falhou]:::falha
  classDef falha fill:#ffdddd,stroke:#cc0000
```

## 7. Ações corretivas
| # | Ação | Tipo (prevenir/detectar/mitigar) | Dono | Prazo | Status |
|---|---|---|---|---|---|
| 1 | | | | | |

## 8. Lições aprendidas
