# Sistema de Fiscalização de Serviços Públicos

Projeto da disciplina Fundamentos de Bancos de Dados (FBD) – 2026.2, UFC.

## Como funciona

O sistema conecta três frentes da fiscalização de serviços públicos (saúde, educação, transporte, saneamento, iluminação, limpeza urbana etc.):

- **Cidadão:** registra denúncias (identificadas ou anônimas), anexa evidências, apoia denúncias de outras pessoas, acompanha o andamento e avalia a solução.
- **Fiscal:** faz a triagem, define a prioridade, encaminha a denúncia ao órgão, agenda e realiza vistorias, registra não conformidades e emite notificações e sanções.
- **Órgão responsável:** recebe notificações e apresenta planos de ação corretiva.
- **Gestor:** mantém os cadastros-base e consulta indicadores e relatórios.

### Ciclo de uma denúncia

1. O cidadão registra a denúncia, que recebe um protocolo único e o status **Aberta**.
2. O status segue sempre esta ordem, sem pular etapas: Aberta → Em Triagem → Encaminhada → Em Vistoria → Em Resolução → Resolvida → Arquivada.
3. Na triagem, o fiscal define a prioridade (Baixa, Média, Alta ou Crítica) e encaminha a denúncia ao órgão da categoria.
4. Se necessário, uma vistoria é agendada e realizada com base nos critérios da categoria. A nota final vai de 0 a 100, ponderada pelo peso dos critérios.
5. Critérios "Não Conforme" geram não conformidades, classificadas como Leve, Moderada, Grave ou Gravíssima.
6. As não conformidades entram em uma notificação formal ao órgão, com prazo de correção baseado no prazo-padrão da gravidade e da categoria.
7. O órgão apresenta um plano de ação corretiva. Se a notificação vencer ou o plano atrasar, o fiscal pode aplicar uma sanção (Advertência, Multa ou Suspensão de Contrato).
8. Com a denúncia resolvida, o cidadão avalia o atendimento (nota de 1 a 5) e pode pedir reabertura em até 15 dias.

Cada mudança de status gera um registro de andamento, que não pode ser editado nem excluído.

### Módulos (requisitos funcionais)

| Módulo | Requisitos |
|---|---|
| Cadastros-base: cidadão, órgão, categoria de serviço, unidade de prestação e fiscal | RF01 a RF05 |
| Denúncias: registro, evidências, andamento, triagem e apoios | RF06 a RF10 |
| Fiscalização: critérios, agendamento de vistorias, resultados, não conformidades e notificações | RF11 a RF15 |
| Resolução e controle: planos de ação, sanções, avaliação, indicadores e prazos-padrão | RF16 a RF20 |

### Principais regras de negócio

- Cidadão, fiscal e órgão com registros vinculados não são excluídos, apenas inativados (ou desligados, no caso do fiscal).
- CPF, e-mail, CNPJ, sigla e matrícula são únicos.
- Um cidadão não apoia a própria denúncia e só apoia cada denúncia uma vez.
- Uma denúncia aceita no máximo 10 evidências.
- Um fiscal só recebe vistorias se estiver ativo e sem outra vistoria no mesmo horário.
- Uma notificação não inclui não conformidades já corrigidas.
- Uma sanção exige notificação vencida ou plano atrasado, e fundamentação legal.
- Os relatórios cobrem no máximo 12 meses.

### Estrutura do código

O fluxo de uma requisição é: **rota → service → repository → banco de dados**.

```
Trabalho-FBD/
├── app.py              # Inicia a aplicação
├── database.py         # Conexão com o banco
├── banco/              # Scripts SQL (tabelas e dados)
├── routes/             # Rotas e páginas
├── services/           # Regras de negócio
├── repositories/       # Consultas ao banco
├── templates/          # Páginas HTML
├── static/css/         # Estilos
└── requirements.txt    # Dependências Python
```

## Como rodar

**Pré-requisitos:** Python 3.10 ou superior, PostgreSQL em execução e Git.

1. Clone o repositório e entre na pasta:

   ```bash
   git clone https://github.com/M1guel-V1ana/Trabalho-FBD.git
   cd Trabalho-FBD
   ```

2. Crie e ative um ambiente virtual:

   ```bash
   python -m venv .venv
   source .venv/bin/activate      # Linux/macOS
   .venv\Scripts\activate         # Windows
   ```

3. Instale as dependências:

   ```bash
   pip install -r requirements.txt
   ```

4. Crie o banco de dados no PostgreSQL:

   ```sql
   CREATE DATABASE fiscalizacao;
   ```

5. Execute os scripts SQL da pasta `banco/`: primeiro o que cria as tabelas e depois o que insere os dados, se houver.

   ```bash
   psql -U postgres -d fiscalizacao -f banco/NOME_DO_SCRIPT.sql
   ```

6. Abra o `database.py` e informe usuário, senha, host, porta e nome do banco (`fiscalizacao`).

7. Inicie a aplicação:

   ```bash
   python app.py
   ```

8. Abra o navegador em `http://localhost:5000`.

## Solução de problemas

- **Erro de conexão com o banco:** confira se o PostgreSQL está rodando e se as credenciais do `database.py` estão corretas.
- **`ModuleNotFoundError`:** o ambiente virtual não está ativo ou as dependências não foram instaladas (passos 2 e 3).
- **Porta em uso:** feche o programa que usa a porta 5000 ou altere a porta no `app.py`.
