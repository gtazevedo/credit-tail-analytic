= Automatização do Pipeline de Dados <sec_pipeline_automacao>

Para assegurar que a coleta de dados, a estimação econométrica e as simulações de carteira sigam um fluxo padronizado, o projeto foi estruturado com práticas de DataOps e MLOps.

== Definição da ferramenta de orquestração de pipeline do fluxo de trabalho <sec_ferramenta_pipeline>

A automação baseia-se no pacote modular `credit_tail_analytics`, gerenciado via `Poetry`. A estrutura permite reproduzir os resultados por meio de versões fixas de pacotes e sementes pseudoaleatórias, com execução local sem dependência de serviços em nuvem e possibilidade de acoplamento futuro a Airflow ou MLflow.

== Modelo do fluxo de trabalho <sec_modelo_fluxo>

O fluxo de atividades compreende etapas sequenciais integradas, desde a ingestão até a auditoria financeira (@fig_pipeline_fluxo). O processamento divide-se em três módulos sequenciais: ingestão e 
estimação do EGARCH-t com dados da ANBIMA e do BACEN, a calibração dos modelos K-Means e HMM com cômputo da pontuação do ensemble, e execução do backtest financeiro com validação por _bootstrap_ 
em blocos contíguos fixos de 20 dias úteis (10.000 iterações).

#import "@preview/diagraph:0.3.2": raw-render

#figure(
  placement: auto,
  [#pad(bottom: 0.2em,
    raw-render(
```dot
digraph G {
    rankdir=TB;
    nodesep=0.14;
    ranksep=0.11;
    compound=true;
    newrank=true;
    
    // Configurações globais
    node [
        fontname="Arial",
        fontsize=7.3,
        shape=box,
        style="rounded,filled",
        color="#94a3b8",
        penwidth=0.7,
        margin="0.05,0.03"
    ];
    edge [
        fontname="Arial",
        fontsize=6.8,
        color="#475569",
        arrowsize=0.6,
        penwidth=0.7
    ];

    // Bloco 1: Ingestão e Pré-Processamento
    subgraph cluster_0 {
        label="1. Ingestão, Saneamento & Filtro de Volatilidade (DataOps)";
        fontsize=8;
        fontname="Arial";
        color="#cbd5e1";
        style="rounded,dashed";
        bgcolor="#f8fafc";
        
        {
            rank=same;
            anbima [label="ANBIMA REUNE\nNegócios secundários (PU, taxa, volume)\nFiltro de liquidez (exclusão ≥ 95% Faixa 3 no IS)", fillcolor="#eef2ff"];
            bacen [label="BACEN (SGS)\nSéries macro diárias\nCDI, Selic e IPCA", fillcolor="#eef2ff"];
        }
        
        features [
            label="Pré-processamento & Engenharia Inicial\n• Spread equivalente, Delta_Spread e Taxa_ZScore (60d)",
            fillcolor="#ffffff"
        ];
        
        egarch [
            label="Módulo Econométrico AR(1)-EGARCH(1,1,1)-t\nVolatilidade condicional σ_t, resíduos z_t, VaR/ES 99% e ES_Lag5_Diff\nLimite superior de variância e limite inferior de graus de liberdade (ν ≥ 2,05)",
            fillcolor="#f1f5f9"
        ];

        norm [
            label="Padronização das Entradas de Clusterização (IS → OOS)\n• Winsorização bilateral (1% / 99% no IS) e RobustScaler por ativo",
            fillcolor="#ffffff"
        ];

        anbima -> features;
        bacen -> features;
        features -> egarch [label=" Séries estacionárias"];
        egarch -> norm [label=" Variáveis de cauda"];
    }

    // Bloco 2: Modelagem de Regimes e Ensemble
    subgraph cluster_1 {
        label="2. Modelagem de Regimes & Ponderação Ensemble (MLOps)";
        fontsize=8;
        fontname="Arial";
        color="#cbd5e1";
        style="rounded,dashed";
        bgcolor="#fffbeb";
        
        {
            rank=same;
            kmeans [
                label="K-Means (k=3)\nLinha de base estática (atemporal)\nCentróides ordenados por risco\n(Verde, Amarelo, Vermelho)",
                fillcolor="#fef3c7"
            ];
            hmm [
                label="Gaussian HMM (k=3)\nDependência temporal estocástica\nMatriz 3x3 c/ regularização Laplace\nFiltragem causal Forward-Only (OOS)",
                fillcolor="#fef3c7"
            ];
        }
        
        ensemble [
            label="Ensemble Ponderado & Suavização Temporal\nScore = 100 × (0,30 × Prob_Crise_HMM + 0,70 × Prob_Crise_KMeans)\nSuavização exponencial móvel (EMA, span=21d; limiares 35 / 60)",
            fillcolor="#e0e7ff"
        ];

        kmeans -> ensemble [label=" Prob KM"];
        hmm -> ensemble [label=" Prob HMM"];
    }

    // Conexão inter-clusters
    norm -> kmeans [label=" Treino IS / Inferência OOS"];
    norm -> hmm [label=" Treino IS / Inferência OOS"];

    // Bloco 3: Backtest e Validação
    subgraph cluster_2 {
        label="3. Simulação Tática, Backtest Financeiro & Auditoria Estatística";
        fontsize=8;
        fontname="Arial";
        color="#cbd5e1";
        style="rounded,dashed";
        bgcolor="#f0fdf4";
        
        backtest [
            label="Simulador Tático de Carteira (Backtest Out-of-Sample)\n• Regras de desinvestimento (Vende Amarelo / Vende Vermelho) com execução em t+1\n• Custo de transação de 50 bps e quarentena de 180 dias úteis",
            fillcolor="#dcfce7"
        ];
        
        auditoria [
            label="Auditoria & Validação de Significância Estatística\n• 10.000 iterações de Block Bootstrap em blocos fixos de 20 du (alfa vs Buy-and-Hold)\n• Métricas de desempenho: Calmar Ratio, Drawdown, Turnover e Lead Time",
            fillcolor="#bbf7d0"
        ];

        ensemble -> backtest [label=" Sinais diários"];
        backtest -> auditoria [label=" Curvas de PnL"];
    }
}
```
    )
  )
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]
  ],
  caption: [Diagrama do Fluxo de Atividades do Pipeline de Risco e Backtest.]
) <fig_pipeline_fluxo>

== Códigos/telas <sec_codigos_telas>

#block(breakable: false)[
  A estrutura é modularizada em `data/` (coleta e cadastro), `models/` (volatilidade e regimes), `analysis/` (backtest e bootstrap) e `visualization/` (relatórios diagnósticos). 
  Toda a implementação se encontra em código aberto no endereço #link("https://github.com/gtazevedo/credit-tail-analytic")[https://github.com/gtazevedo/credit-tail-analytic].
]

#block(breakable: false)[
  A classe `CreditRiskEngine` (`risk_pipeline.py`) orquestra as etapas de modelagem e consolidação:

  ```python
  df_vol = VolatilityEstimator().build_volatility_features(df_clean, split_date)
  df_res = pd.merge(RegimeClassifier().run_kmeans_regimes(df_vol, split_date, features),
                    RegimeClassifier().run_hmm_regimes(df_vol, split_date, features), on=['Ticker', 'Data', 'Indexador_Grupo'])
  score = (0.30 * df_res['Prob_Crise_HMM'].fillna(0) + 0.70 * df_res['Prob_Crise_KMeans'].fillna(0)) * 100
  df_res['Credit_Tail_Risk_Score'] = score.groupby(df_res['Ticker']).transform(
      lambda x: x.ewm(span=21, min_periods=1, adjust=False).mean()
  )
  ```
]

A execução no terminal confirma a aderência das fases:

```text
[INFO] EGARCH(1,1,1)-t (N=772): LB=67.5%, ARCH-LM=95.5% | Ensemble ótimo IS (w_HMM=0.30, Calmar=1.268)
[INFO] OOS: B&H=22.34% | HMM Vende Amarelo=35.61% (p=0.0475) | Ensemble=29.10% (Calmar=1.783, p=0.0310)
```
