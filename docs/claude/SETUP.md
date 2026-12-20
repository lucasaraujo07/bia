# SETUP — Claude Code na EC2 bia-dev-claude

```
Notebook ──SSM──▶ bia-dev-claude (c7i-flex.large, AL2023)
                    └── tmux → Claude Code em /home/ec2-user/bia
                         ├── AWS CLI → IAM Role da instância (sem access keys)
                         └── gh / git → repositório da formação
Notebook ──SSM──▶ bia-dev (labs do Lucas; Claude não altera)
```

---

## Etapa 1 — Proteger o root (console)

*Security credentials* do root: **MFA** atribuído e **Access keys** vazio.

---

## Etapa 2 — Launch da bia-dev-claude

| Campo | Valor |
|---|---|
| Name | `bia-dev-claude` + tags `Projeto=bia`, `Ambiente=dev`, `Owner=lucas` |
| AMI | **Amazon Linux 2023, 64-bit (x86)** (não Amazon Linux 2) |
| Instance type | **c7i-flex.large** (elegível no plano gratuito, 4 GB) |
| Key pair | Proceed without a key pair |
| Network | Mesma VPC e sub-rede da bia-dev; auto-assign public IP igual ao da bia-dev |
| Security group | Novo, **sem regras de entrada** |
| Storage | 20 GB gp3 |
| IAM instance profile | **A mesma role da bia-dev** (SSM + permissões dos labs) |
| Metadata version | V2 only |

User data (opcional):
```bash
#!/bin/bash
dnf install -y git docker tmux
systemctl enable --now docker
usermod -aG docker ec2-user
```

---

## Etapa 3 — Validar (N0)

Console → EC2 → bia-dev-claude → *Connect* → *Session Manager*:
```bash
sudo -iu ec2-user
free -h; cat /etc/os-release | head -2
aws sts get-caller-identity
aws configure get region || echo "sem região padrão"
git --version; docker --version; tmux -V
```

Se não houver região padrão: `aws configure set region <região>` (só região, sem credenciais).

---

## Etapa 4 — Instalar o Claude Code (N1)

```bash
curl -fsSL https://claude.ai/install.sh | bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
claude --version
claude doctor
```

Se o instalador falhar no AL2023, usar o repositório `dnf` oficial (RHEL/Fedora) da documentação de setup do Claude Code.

---

## Etapa 5 — GitHub e clone do repositório (N1)

Uma credencial só, restrita ao repositório, serve para `git` e `gh`:

1. No GitHub: *Settings → Developer settings → Fine-grained tokens → Generate*
   - Repository access: **Only select repositories** → repositório da formação
   - Permissions: Contents RW, Pull requests RW, Actions Read, Metadata Read
   - Expiração: 90 dias
2. Na bia-dev-claude:
```bash
sudo dnf install -y 'dnf-command(config-manager)'
sudo dnf config-manager --add-repo https://cli.github.com/packages/rpm/gh-cli.repo
sudo dnf install -y gh
gh auth login          # GitHub.com → HTTPS → Paste an authentication token
gh auth setup-git
gh auth status
git config --global user.name  "Lucas Araújo e Silva"
git config --global user.email "<seu e-mail do GitHub>"
git clone https://github.com/<usuario>/<repositorio>.git ~/bia
cd ~/bia && git log --oneline -3
```

Token só no terminal, **nunca no chat**.

---

## Etapa 6 — Instalar contexto e agente (N2)

1. No GitHub web: *Add file → Upload files* → `setup-claude-bia.sh` → **Create a new branch**: `claude/setup`.
2. Na bia-dev-claude:
```bash
cd ~/bia
git fetch origin && git switch claude/setup
bash setup-claude-bia.sh .
git status
```

---

## Etapa 7 — Login e primeiro teste

```bash
cd ~/bia
tmux new -s claude
claude
```
Abrir o link no navegador do notebook, entrar com a conta **Pro**, colar o código no terminal e confiar na pasta `/home/ec2-user/bia`.

No Claude Code: `/status` e `/agents` (deve listar `arquiteto-aws`).

Pedido sugerido:
> Use o agente arquiteto-aws para levantar o estado atual do ambiente BIA apenas com comandos N0 (as duas EC2, role, ECS, ECR, RDS, git). Depois me apresente o plano para preencher os ⚠️ PREENCHER do CLAUDE.md e o desenho Mermaid do estado atual em docs/arquitetura/estado-atual.md. Não edite nada antes do meu APROVADO.

Depois: commit e PR da branch `claude/setup` (N2).

---

## Rotina de uso

1. Ligar a bia-dev-claude.
2. Session Manager → `sudo -iu ec2-user` → `tmux attach -t claude` (ou `tmux new -s claude`, `cd ~/bia`, `claude`).
3. No Claude: começar pedindo `git fetch` + status (a bia-dev pode ter feito push).
4. Ao final: sair do Claude e **desligar a bia-dev-claude**.

---

## Checklist final

- [ ] Root com MFA e sem access keys
- [ ] bia-dev-claude no ar, `free -h` ~3,7 GB, SSM conectando
- [ ] `aws sts get-caller-identity` mostra a role da instância
- [ ] Claude Code instalado, `claude doctor` sem erros, login Pro feito
- [ ] `gh auth status` OK e repositório clonado em `~/bia`
- [ ] `setup-claude-bia.sh` executado na branch `claude/setup`
- [ ] `arquiteto-aws` aparecendo em `/agents`
- [ ] `CLAUDE.md` sem ⚠️ PREENCHER pendentes
