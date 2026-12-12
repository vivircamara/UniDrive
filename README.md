#  UniDrive - Caronas Universitárias

O **UniDrive** é uma plataforma de caronas universitárias voltada para conectar estudantes que realizam trajetos semelhantes no dia a dia acadêmico. O objetivo principal é oferecer uma solução acessível, segura e justa para a divisão de custos de viagem entre motoristas e passageiros, fomentando a sustentabilidade e a integração na comunidade acadêmica.

## O que faz

O UniDrive conecta passageiros e motoristas dentro da comunidade acadêmica, permitindo:

- **Cadastro e login** com e-mail institucional (autenticação via Supabase).
- **Solicitar carona (passageiro)**: escolher origem e destino, definir número de passageiros e visualizar opções/rotas disponíveis; criar solicitação de carona com data/hora e sugestão de preço.
- **Oferecer carona (motorista)**: cadastrar/usar veículo, definir rota, vagas, data/hora e preço; gerenciar ofertas.
- **Descobrir viagens**: tela para explorar solicitações e ofertas disponíveis, com filtros e ordenações.
- **Histórico**: acompanhamento de caronas solicitadas, oferecidas, em andamento, concluídas, canceladas e expiradas.
- **Detalhes da rota/carona**: visualização em mapa (Flutter Map), cálculo e uso de rotas, print da tela de detalhes.
- **Conta e perfil**: edição de dados do perfil e acesso a configurações.
- **Painel administrativo (apenas para administrador so sistema)**: indicadores e relatórios (dashboard) para acompanhamento de uso e qualidade.

## O que foi feito

- Autenticação com fluxo de login/cadastro, controle de sessão e rotas protegidas/observadores.
- Modelos principais: profile, ride, offer, request, vehicle.
- Repositórios para autenticação, perfil, veículos e caronas (integração com Supabase).
- Telas principais: boas-vindas, login, cadastro, menu de navegação flutante inferior, home (abas solicitar/oferecer), descobrir, histórico, conta, fluxo de solicitação de carona, detalhes de carona/rota, registro/edição de veículo, calculo e sugestão de preço
- Recursos de mapa e geocodificação e rotas
- Área administrativa com dashboard e exportação de relatórios.
- Migrations SQL versionadas em `supabase/migrations/` cobrindo perfis, veículos, caronas, regras, políticas e ajustes de segurança e funcionalidades ao longo do projeto.

### Lógica de Precificação e Divisão de Custos

A precificação do UniDrive não visa ao lucro comercial, mas sim à recomposição justa dos gastos envolvidos no deslocamento. O cálculo é baseado em dois pilares:
* **Combustível:** Distância da rota (km) ÷ Consumo (km/L) × Preço do Litro.
* **Desgaste/Manutenção:** Distância total rodada (km) × Taxa de Depreciação (R\$ 0,20 / km).
O custo total da viagem (Combustível + Desgaste) é dividido igualmente entre todos os passageiro do veículo.

## Estrutura de Tecnologia

### Backend & Banco de Dados (Supabase)
O projeto utiliza o **Supabase** como BaaS (Backend as a Service), gerenciando:
- [x] Infraestrutura provisionada na nuvem
- [x] Repositório conectado para integração contínua (CI/CD)
- [x] Banco de dados relacional PostgreSQL (Tabelas de Usuários, Caronas, Veículos e rotas)
- [x] Autenticação de estudantes


### Frontend (Flutter)
- [x] Telas iniciais e prototipação em andamento
- [x] Criação do arquivo de inicialização 
- [x] Codificação da tela que foram prototipadas
- [x] Integração de Geolocalização: Implementação de APIs de mapas para cálculo automatizado de distâncias.
- [x] Criação do fluxo
- [x] Integração com backend e banco de dados (supabase)
- [x] Teste com dados
- [x] Upload do projeto no github

## Futuras atualizações

Algumas possíveis evoluções do projeto:

* Melhorias de notificações (status da carona, novas solicitações, etc.).
* Avaliação e feedback entre usuários após viagens.
* Chat com os motorista
* Personalização do email de autenticação
* Regras mais avançadas de matching e filtros (horários, preferências, campus).
* Refinamento de UX/UI e acessibilidade.
* Refinamento e estruturação estratégica de dados para a construção de dashboards orientados à geração de valor
* Sistema de pagamento

## Pré-visualização

#### Tela Home, Descubra viagem disponíveis, Histórico e Dashboard
<img width="234" height="500" alt="home" src="https://github.com/user-attachments/assets/1fd0e38b-c6d1-4f67-8e07-89b927852d12" />
<img width="234" height="500" alt="descubra" src="https://github.com/user-attachments/assets/d140d337-f421-4376-b6b7-58b611e3e267" />
<img width="234" height="500" alt="history" src="https://github.com/user-attachments/assets/ef256d46-ef09-4460-a784-993cd2ad3ca3" />
<img width="234" height="500" alt="dashboard" src="https://github.com/user-attachments/assets/b7413847-10a3-4208-becd-31534df6b327" />

#### Tela de cálculo e sugestor de preço
<img width="234" height="500" alt="sugestor de preco" src="https://github.com/user-attachments/assets/30d738ee-d2a4-4ef0-82cc-59760ad3f052" />
<img width="234" height="500" alt="calculo" src="https://github.com/user-attachments/assets/201b6fe5-25ce-44d6-bb34-3b8a3ee78ac9" />

## Como instalar e rodar

### Pré-requisitos

- [Flutter](https://docs.flutter.dev/get-started/install) instalado e configurado (`flutter doctor`).
- Conta/projeto no [Supabase](https://supabase.com/).
- (Opcional) Emulador Android/iOS ou dispositivo físico.

### 1) Clonar o repositório

```bash
git clone https://github.com/vivircamara/UniDrive.git
cd unidrive_v2c
```

### 2) Configurar variáveis de ambiente

O app utiliza `flutter_dotenv` e espera um arquivo `.env` na raiz do projeto (veja `pubspec.yaml`: `assets` inclui `.env`).
Use como base o arquivo de exemplo:

- env.example

### 3) Instalar dependências

```bash
flutter pub get
```

### 4) (Opcional) Configurar o Supabase local/remote

- As migrations estão em `supabase/migrations/`. Aplique-as no seu projeto Supabase (Dashboard SQL Editor ou Supabase CLI), conforme seu fluxo.
- Garanta que as tabelas e políticas necessárias existam (perfis, veículos, caronas, etc.), alinhadas às migrations do repositório.

### 5) Rodar o aplicativo

```bash
flutter run
```

Para rodar em uma plataforma específica, por exemplo:

```bash
flutter run -d chrome
flutter run -d android
```

## Equipe
* Desenvolvido em conjunto por Fernanda Borges, Leticia Pires, Nelson Neto e Viviane Câmara para a disciplina de Projeto Aplicado III.
