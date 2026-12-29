# Terraform-Local — Laboratório DevOps


Infraestrutura **100% local** para estudar DevOps na prática: provisionamento com **Terraform**, orquestração com **Kubernetes (k3s)**, entrega contínua com **Argo CD** (GitOps) e uma stack de **observabilidade**. O cluster roda dentro de uma **máquina virtual na máquina local**, então dá para destruir e recriar o ambiente quando quiser, sem gastar com cloud e sem mexer no sistema do host.

---

## Objetivos

- Praticar **Infraestrutura como Código (IaC)** com Terraform.
- Criar e acessar uma **VM local** que serve de servidor do laboratório.
- Subir e operar um cluster Kubernetes leve com **k3s** dentro da VM.
- Aplicar **GitOps** com Argo CD: o estado do cluster vem do Git.
- Montar a observabilidade completa: **métricas, logs e traces**.
- Testar plugins e ferramentas do ecossistema cloud native (ingress, cert-manager, secrets, policies etc.).
- Documentar cada etapa para consultar depois.

---

## Stack

| Camada | Ferramenta | Papel |
|---|---|---|
| Virtualização | [KVM/libvirt](https://libvirt.org/), [VirtualBox](https://www.virtualbox.org/) ou [Multipass](https://multipass.run/) | Hospeda a VM onde o cluster roda |
| IaC | [Terraform](https://developer.hashicorp.com/terraform) | Cria a VM e provisiona os recursos base |
| Sistema da VM | Ubuntu Server (cloud-init) | SO da VM, configurado no primeiro boot (usuário, chave SSH, pacotes) |
| Configuração | [Ansible](https://docs.ansible.com/) | Configura as VMs depois do boot, instala o k3s no server e nos agentes e instala o Argo CD no control plane |
| Cluster | [k3s](https://k3s.io/) | Kubernetes leve instalado dentro da VM |
| GitOps | [Argo CD](https://argo-cd.readthedocs.io/) | Sincroniza as aplicações a partir do repositório [k8s-gitops](https://github.com/DereckSilva/k8s-gitops) |
| Ingress | Traefik (padrão do k3s) / NGINX Ingress | Exposição de serviços |
| TLS | [cert-manager](https://cert-manager.io/) | Certificados (self-signed / CA local) |
| Métricas | [Prometheus](https://prometheus.io/) + [Grafana](https://grafana.com/) (kube-prometheus-stack) | Coleta e dashboards |
| Logs | [Loki](https://grafana.com/oss/loki/) + Promtail / Grafana Alloy | Agregação de logs |
| Traces | [Tempo](https://grafana.com/oss/tempo/) / [OpenTelemetry Collector](https://opentelemetry.io/) | Tracing distribuído |
| Alertas | Alertmanager | Regras e notificações |
| Segredos | [HashiCorp Vault](https://developer.hashicorp.com/vault/docs) | Armazenamento de segredos e integração planejada com o cluster |
| Extras (opcional) | Argo Rollouts, Kyverno, MetalLB, Velero | Deploy progressivo, policies, LoadBalancer, backup |

---

## Arquitetura

O laboratório é composto por três repositórios que atuam em conjunto.

| Repositório | Responsabilidade |
|---|---|
| **Terraform-Local** (este) | Provisionamento da infraestrutura local, instalação do k3s e do Argo CD. |
| [k8s-gitops](https://github.com/DereckSilva/k8s-gitops) | Manifests Kubernetes e estado desejado do cluster. |
| [kasugai-hub](https://github.com/DereckSilva/kasugai-hub) | Aplicação de estudo, testes, imagem Docker e pipeline do GitHub Actions. |

O Kasugai Hub será a aplicação utilizada para praticar a entrega contínua no laboratório. O GitHub Actions publicará a imagem no Docker Hub e atualizará a versão no k8s-gitops. O Argo CD sincronizará os manifests no cluster provisionado por este repositório.

```
┌────────────────────────── Máquina local (host) ──────────────────────────┐
│                                                                           │
│   Terraform · Ansible · kubectl · ssh                                     │
│        │                                                                  │
│        │ cria a VM / SSH (Ansible) / API do Kubernetes (6443)             │
│        ▼                                                                  │
│   ┌──────────────────────── VM (Ubuntu Server) ───────────────────────┐   │
│   │                                                                    │   │
│   │   ┌──────────────────────── Cluster k3s ───────────────────────┐  │   │
│   │   │                                                             │  │   │
│   │   │   ┌─────────┐      ┌───────────┐                            │  │   │
│ Git ──────►│ Argo CD │─────►│   Apps    │                            │  │   │
│   │   │   └─────────┘      └─────┬─────┘                            │  │   │
│   │   │                          │                                  │  │   │
│   │   │   ┌──────────────────────▼──────────────────────┐           │  │   │
│   │   │   │ Observabilidade: Prometheus · Loki · Tempo  │           │  │   │
│   │   │   │                  Grafana · Alertmanager     │           │  │   │
│   │   │   └─────────────────────────────────────────────┘           │  │   │
│   │   └─────────────────────────────────────────────────────────────┘  │   │
│   └────────────────────────────────────────────────────────────────────┘   │
└───────────────────────────────────────────────────────────────────────────┘
```

**Fluxo:**
1. O Terraform cria a VM na máquina local (disco, rede, chave SSH e cloud-init).
2. No primeiro boot, o cloud-init cria o usuário, libera a chave SSH e instala os pacotes básicos.
3. O **Ansible** se conecta à VM por SSH (hosts do `inventory.ini`) e instala o k3s com o playbook `install-k3s.yaml`: primeiro no server (control plane), depois nos agentes (workers).
4. O host acessa o cluster pelo **kubeconfig** copiado da VM.
5. O **Ansible** instala o Argo CD no control plane com o playbook `instalacao-argo.yaml` (namespace `argocd` + manifests oficiais). Os demais componentes base (cert-manager, ingress) ainda serão definidos.
6. O Argo CD lê os manifests do repositório [k8s-gitops](https://github.com/DereckSilva/k8s-gitops) e sincroniza as aplicações (padrão *App of Apps*).
7. A stack de observabilidade coleta métricas, logs e traces do cluster e das aplicações.

---

## Máquina virtual

Todo o laboratório roda dentro de uma VM criada na máquina local. Assim o host fica limpo e o ambiente se aproxima de um servidor real, acessado remotamente.

**Recursos recomendados para a VM:**

| Recurso | Mínimo | Recomendado |
|---|---|---|
| vCPU | 2 | 4 |
| Memória | 4 GB | 8 GB |
| Disco | 30 GB | 50 GB |
| SO | Ubuntu Server 22.04 LTS | Ubuntu Server 24.04 LTS |

**Rede e conexão:**
- A VM recebe um IP fixo na rede interna do hypervisor (ex.: `192.168.122.10` no libvirt).
- A conexão do host com a VM é feita por **SSH com chave** (sem senha).
- O kubeconfig do k3s (`/etc/rancher/k3s/k3s.yaml`) é copiado para o host, trocando `127.0.0.1` pelo IP da VM.
- A porta **6443** (API do Kubernetes) e as portas do ingress (**80/443**) precisam estar acessíveis a partir do host.

**Opções para criar a VM:**
- **KVM/libvirt** + provider [`dmacvicar/libvirt`](https://registry.terraform.io/providers/dmacvicar/libvirt/latest) — melhor opção no Linux e toda criada via Terraform.
- **VirtualBox** / **Multipass** — mais simples para começar, mas com menos integração com o Terraform.

---

## Estrutura do repositório (planejada)

```
.
├── terraform/
│   ├── modules/
│   │   └── vm/             # Criação da VM (disco, rede, cloud-init)
│   ├── environments/
│   │   └── local/          # Configuração do ambiente local
│   └── README.md
├── cloud-init/             # Templates de user-data da VM
├── ansible/
│   ├── inventory.ini       # Hosts gerenciados (grupos server, agentes e redis)
│   ├── playbooks/
│   │   ├── install-k3s.yaml        # Instala o k3s no server e nos agentes
│   │   ├── liberacao-porta.yaml    # Regras de firewall (ufw) entre as VMs
│   │   ├── config-redis.yaml       # Instala e configura o Redis
│   │   └── instalacao-argo.yaml    # Instala o Argo CD no control plane
│   └── scripts/
│       └── conexao.sh      # Registra as chaves SSH e testa a conexão com as VMs
├── observability/
│   ├── prometheus/
│   ├── grafana/            # Dashboards e datasources
│   ├── loki/
│   └── tempo/
├── scripts/                # Scripts auxiliares (setup, kubeconfig, teardown)
├── docs/                   # Anotações e guias de estudo
└── README.md
```

> Os manifests do Kubernetes (App of Apps, aplicações e plataforma) ficam no repositório [k8s-gitops](https://github.com/DereckSilva/k8s-gitops), lido pelo Argo CD.
>
> A estrutura vai mudar conforme o laboratório evoluir.

---

## Pré-requisitos

**No host (máquina local):**
- Linux com **virtualização habilitada na BIOS** (Intel VT-x / AMD-V)
- Recursos livres para a VM: pelo menos **4 vCPUs e 8 GB de RAM**
- Um hypervisor: **KVM/libvirt** (`qemu-kvm`, `libvirt-daemon-system`, `virtinst`) ou VirtualBox/Multipass
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- Cliente SSH e um par de chaves (`ssh-keygen -t ed25519`)
- [Argo CD CLI](https://argo-cd.readthedocs.io/en/stable/cli_installation/) (opcional)

**Na VM:** nada manual — o cloud-init prepara o usuário e o SSH, e o Ansible instala o k3s.

---

## Boas práticas adotadas

- Nada é aplicado manualmente no cluster: o que existe vem do Terraform, do Ansible ou do Argo CD.
- A VM é descartável: qualquer configuração dela fica no cloud-init/Terraform/Ansible, nunca feita à mão.
- `terraform.tfstate`, arquivos `*.tfvars` com dados sensíveis, chaves SSH e kubeconfigs **não** vão para o Git.
- Versões de providers e imagens sempre fixadas.
- Mudanças passam por `terraform fmt`, `terraform validate` e `terraform plan` antes do `apply`.

---

## Gerenciamento e fluxo de entrega

O planejamento do projeto inteiro (infraestrutura, GitOps e aplicação) fica num único quadro:

**[Kasugai Hub - quadro de entrega (GitHub Projects)](https://github.com/users/DereckSilva/projects/4/views/4)**

Cada tarefa é uma issue no repositório onde o trabalho acontece, com uma label de fase. A ordem de execução é definida pelas dependências **"blocked by"** de cada issue: uma tarefa só deve começar quando as issues que a bloqueiam estiverem fechadas.

```mermaid
flowchart LR
    subgraph TL["Terraform-Local"]
        A0["0 Pré-requisitos"] --> A1["1 Provider libvirt"] --> A2["2 Rede e discos"] --> A3["3 VMs"] --> A4["4 Cluster k3s"] --> A41["4.1 Redis"]
    end
    subgraph K8["k8s-gitops"]
        B5["5 Cluster: ArgoCD, storage, cert-manager"] --> B51["5.1 Vault com k8s auth"] --> B52["Banco e deploy da aplicação"] --> B6["6 CD com ArgoCD"]
    end
    subgraph APP["kasugai-hub"]
        C1["3 Base, Inertia + React e prototipagem"] --> C2["4 Cadastro e acesso"] --> C3["5 Ordens e orçamentos"] --> C4["6 WhatsApp e prazos"] --> C6["7 Testes, CI e CD"]
    end
    A4 --> B5
    C6 -->|"imagem no Docker Hub"| B52
```

| Repositório | Responsável por | Issues |
| --- | --- | --- |
| [Terraform-Local](https://github.com/DereckSilva/Terraform-Local) | VMs no KVM, cluster k3s e Redis | [ver issues](https://github.com/DereckSilva/Terraform-Local/issues?q=is%3Aissue) |
| [k8s-gitops](https://github.com/DereckSilva/k8s-gitops) | Manifests, ArgoCD, Vault e deploy | [ver issues](https://github.com/DereckSilva/k8s-gitops/issues?q=is%3Aissue) |
| [kasugai-hub](https://github.com/DereckSilva/kasugai-hub) | Aplicação Laravel + Inertia + React e pipeline de CI | [ver issues](https://github.com/DereckSilva/kasugai-hub/issues?q=is%3Aissue) |

---

## Referências

- [Documentação do Terraform](https://developer.hashicorp.com/terraform/docs)
- [Provider libvirt para Terraform](https://registry.terraform.io/providers/dmacvicar/libvirt/latest/docs)
- [cloud-init](https://cloudinit.readthedocs.io/)
- [Documentação do Ansible](https://docs.ansible.com/)
- [Documentação do k3s](https://docs.k3s.io/)
- [Documentação do Argo CD](https://argo-cd.readthedocs.io/)

---

## Licença

Projeto pessoal de estudo. Pode usar e adaptar à vontade.
