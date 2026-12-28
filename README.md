# BraFurries Database

Autoridade do schema MariaDB usado pela plataforma [BraFurries](https://brafurries.com.br). Toda mudança de estrutura consumida pela API e pelo Coddy nasce, é revisada e é validada aqui.

> **English:** Schema authority for the MariaDB database shared by the BraFurries API and the Coddy Discord bot, with versioned Flyway migrations and disposable validation.

**MariaDB 10.6 · Flyway · Docker Compose · Python · GitHub Actions**

## Por que um repositório só para o banco

A API em Java e o bot em Python usam o mesmo banco. Se cada um alterasse as tabelas por conta própria, uma mudança poderia quebrar o outro. Com uma única autoridade:

- **toda mudança tem histórico** em SQL versionado e revisado;
- **as responsabilidades ficam registradas**, com o dono de cada tabela, quem lê e quem grava;
- **versões diferentes convivem**, porque a estrutura nova é adicionada antes de a antiga ser retirada;
- **nenhuma aplicação altera o schema** ao iniciar.

```mermaid
flowchart LR
  DB["BraFurries-Database"] -->|"migrations revisadas"| Maria[("MariaDB")]
  API["BraFurries API"] --> Maria
  Coddy["Coddy"] --> Maria
```

O schema passa de 200 tabelas, com mais de 100 migrations versionadas. Cobre identidade, comunidades, eventos, processos seletivos, Creator Studio, gestão comercial e os recursos do Coddy.

## Como uma mudança entra

1. Identificar no [manifesto de responsabilidades](ownership/) quem lê e grava cada tabela.
2. Escrever a migration em `flyway/sql/versioned/`, seguindo a [política de nomes](docs/migrations/).
3. Validar em um MariaDB descartável, localmente e no CI.
4. Revisar compatibilidade, impacto nos dados e ordem de publicação.
5. Aplicar em produção numa etapa separada e autorizada.

> [!IMPORTANT]
> Fazer merge aqui **não** altera a produção. A adoção do Flyway em produção é uma operação separada, descrita em [governança do schema](docs/governance.md).

## Validação local

Requisitos: Python 3 e Docker.

```bash
python -m pip install -r validation/requirements.txt
python validation/scripts/validate_repository.py
python validation/scripts/validate_ownership.py
python validation/scripts/validate_migrations.py --allow-official
python validation/scripts/baseline_smoke_test.py
```

O último comando cria o schema de partida em um MariaDB temporário. Os demais testes e os detalhes estão no [guia de validação](docs/runbooks/local-validation.md).

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`flyway/`](flyway/) | Baseline e migrations SQL |
| [`ownership/`](ownership/) | Responsáveis, leitores e escritores de cada tabela |
| [`validation/`](validation/) | Ambiente descartável e validadores |
| [`docs/`](docs/) | Decisões, compatibilidade, publicações e procedimentos |

Leia também [ARCHITECTURE.md](ARCHITECTURE.md) e as [regras de contribuição](AGENTS.md).

## Segurança

Este repositório não contém dados reais, credenciais nem exportações brutas da produção, e não autoriza acesso a ela.

## Ecossistema

| Repositório | Papel |
|---|---|
| [BraFurries-API](https://github.com/BraFurries/BraFurries-API) | Regras de negócio, autorização e contratos (Java e Spring Boot) |
| [BraFurries-Front-End](https://github.com/BraFurries/BraFurries-Front-End) | Site, painel da plataforma e painel do Coddy (Angular) |
| [BraFurries-Discord](https://github.com/BraFurries/BraFurries-Discord) | Coddy, bot que observa e executa ações no Discord (Python) |
| [BraFurries-Database](https://github.com/BraFurries/BraFurries-Database) | Autoridade do schema e das migrations (MariaDB e Flyway) |

## Autor

Criado e mantido por [Fernando Ribeiro](https://github.com/ferlicio), fundador da BraFurries.
