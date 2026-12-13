= Discussão dos Resultados <sec_discussao_resultados>

A análise empírica avaliou a calibração econométrica das medidas de cauda e o retorno econômico obtido pelas regras de desinvestimento na carteira simulada de debêntures.

== Validação Estatística do Modelo de Risco

A acurácia do modelo EGARCH-t na estimação do Valor em Risco (VaR 99%) foi avaliada pelo Teste de Proporção de Falhas de Kupiec (POF) e pelo Teste de Cobertura Condicional de Christoffersen ($alpha = 0,05$) sobre 663 séries temporais no período _Out-of-Sample_ (2023 a 2026), universo que contempla as debêntures ativas do treino e novas emissões da janela. A @tab_validacao_cauda 
apresenta as taxas de aprovação empíricas e a sensibilidade do teste conjunto.

#figure(
  [
    #set text(size: 7.5pt)
    #set table(inset: (x: 3.5pt, y: 2pt))
    #table(
      stroke: 0.5pt,
      columns: (1.4fr, 0.6fr, 1.3fr, 1.3fr, 1.1fr, 1.1fr, 1.1fr),
      align: (left + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon),
      table.header(
        table.cell(rowspan: 2, align: center + horizon)[*Indexador*],
        table.cell(rowspan: 2, align: center + horizon)[*Total*],
        table.cell(rowspan: 2, align: center + horizon)[*Kupiec POF\ ($alpha = 0,05$)*],
        table.cell(rowspan: 2, align: center + horizon)[*Independência\ ($alpha = 0,05$)*],
        table.cell(colspan: 3, align: center + horizon)[*Cobertura Condicional Conjunta (Christoffersen)*],
        [*$alpha = 0,10$ (90%)*], [*$alpha = 0,05$ (95%)*], [*$alpha = 0,01$ (99%)*],
      ),
      [CDI Percentual], [40], [21 (52,5%)], [40 (100,0%)], [22 (55,0%)], [23 (57,5%)], [27 (67,5%)],
      [CDI Spread], [257], [68 (26,5%)], [224 (87,2%)], [77 (30,0%)], [89 (34,6%)], [112 (43,6%)],
      [IPCA], [365], [207 (56,7%)], [334 (91,5%)], [240 (65,8%)], [254 (69,6%)], [281 (77,0%)],
      [Pré-Fixado], [1], [0 (0,0%)], [0 (0,0%)], [0 (0,0%)], [0 (0,0%)], [0 (0,0%)],
      [*Total Consolidado*], [*663*], [*296 (44,6%)*], [*598 (90,2%)*], [*339 (51,1%)*], [*366 (55,2%)*], [*420 (63,3%)*]
    )
    #v(2pt)
    #align(left, text(size: 8.5pt)[Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Validação de Cauda: Não-Rejeição de Kupiec e Christoffersen no Out-of-Sample (2023–2026).]
) <tab_validacao_cauda>

As taxas de rejeição da Hipótese Nula refletem a magnitude do estresse no mercado secundário doméstico entre 2023 e 2026, marcado pelas recuperações judiciais das Lojas Americanas e da Light S.A., além da reestruturação do Grupo Pão de Açúcar. No grupo 
CDI Percentual, a taxa de não-rejeição de 57,5% (ao nível de 5%) indica que o filtro autorregressivo acompanhou parte das mudanças de volatilidade do período. A baixa frequência de negociação constitui a principal causa de rejeições no teste POF devido a cotações 
esparsas que geram variações discretas de preço que ultrapassam o quantil de 99%. Todavia, o Teste de Independência de Christoffersen exibe não-rejeição de 88,1% no agregado (atingindo 97,5% no CDI Percentual e 90,4% no IPCA), indicando que as violações não ocorreram 
de forma agrupada no tempo (_volatility clustering_). Sob a distribuição t-Student adotada, o Expected Shortfall condicional é derivado analiticamente do mesmo quantil do VaR, compartilhando essa consistência estatística.

== Agilidade de Detecção e Antecipação de Choques (Lead Time)

A capacidade de antecipação temporal (_Lead Time_) foi avaliada a partir de nove episódios empíricos representativos de estresse corporativo ocorridos no mercado secundário doméstico durante a janela _Out-of-Sample_ (2023 a 2026). Estes eventos contemplam recuperações judiciais, 
recuperações extrajudiciais, reperfilamentos e quebras de _covenants_ (_waiver_), abrangendo emissores de diferentes portes e setores econômicos. A @tab_lead_time_consolidado sumariza as métricas de antecipação avaliadas sobre a premissa de emissão ininterrupta de alerta contínuo e 
execução tática orientada pela diretriz de quarentena de 180 dias úteis.

#figure(
  [
    #set text(size: 7pt)
    #set table(inset: (x: 2pt, y: 1.5pt))
    #table(
      stroke: 0.5pt,
      columns: (1.5fr, 0.5fr, 0.9fr, 0.7fr, 0.7fr, 0.7fr, 0.7fr, 0.7fr, 0.7fr),
      align: (left+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon),
      table.header(
        table.cell(rowspan: 2, align: center + horizon)[*Empresa*],
        table.cell(rowspan: 2, align: center + horizon)[*Ev.*],
        table.cell(rowspan: 2, align: center + horizon)[*Máx.\ Spread*],
        table.cell(colspan: 3, align: center + horizon)[*Alerta Contínuo (du)*],
        table.cell(colspan: 3, align: center + horizon)[*Quarentena 180 du (du)*],
        [*KM*], [*HMM*], [*Ens.*],
        [*KM*], [*HMM*], [*Ens.*],
      ),
      [Americanas], [RJ], [560,5%], [7 (AT)], [5 (AN)], [7 (AT)], [2 (AN)], [5 (AN)], [7 (AT)],
      [Oi S.A.], [RJ], [11,8%], [11 (AN)], [11 (AN)], [85 (AT)], [23 (AN)], [41 (AN)], [85 (AT)],
      [Light S.A.], [RJ], [120,9%], [37 (AN)], [81 (AN)], [62 (AN)], [91 (AN)], [92 (AN)], [62 (AN)],
      [CVC Corp], [RP], [21,0%], [477 (AT)], [107 (AN)], [107 (AN)], [68 (AN)], [107 (AN)], [107 (AN)],
      [Multilaser], [WV], [118,4%], [12 (AT)], [22 (AN)], [282 (AT)], [106 (AN)], [106 (AN)], [282 (AT)],
      [Dasa], [RP], [163,8%], [30 (AN)], [75 (AN)], [30 (AN)], [88 (AN)], [105 (AN)], [57 (AN)],
      [Unigel], [RE], [87,5%], [69 (AN)], [255 (AN)], [235 (AN)], [180 (AN)], [180 (AN)], [180 (AN)],
      [Casas Bahia], [RE], [56,1%], [F], [106 (AN)], [F], [F], [173 (AN)], [F],
      [Pão de Açúcar], [RE], [190,7%], [77 (AT)], [793 (AN)], [148 (AN)], [178 (AN)], [180 (AN)], [180 (AN)]
    )
    #v(2pt)
    #align(left, text(size: 8.5pt)[Nota: Valores em dias úteis (du) para sinal Vermelho. RJ/RE = Rec. Jud./Extrajud.; RP = Reperf.; WV = Waiver; AN = Antecipado; AT = Atraso; F = Falhou. \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Resumo Comparativo de Lead Time em Eventos Corporativos (Dias Úteis).]
) <tab_lead_time_consolidado>

Os resultados da @tab_lead_time_consolidado evidenciam diferentes comportamentos dos modelos conforme a velocidade de alteração no prêmio de risco do emissor. Em casos de perda progressiva de solvência, 
o HMM apresentou maior antecedência no alerta contínuo, antecipando o evento da Unigel em 357 dias úteis (frente a 253 dias do K-Means) e o da CVC Corp em 78 dias, intervalo no qual o K-Means registrou 
maior latência pela manutenção temporária do spread em patamar intermediário. Por outro lado, em reprecificações imediatas associadas a fatos relevantes não refletidos em cotações prévias, como nas Lojas 
Americanas (spread de 560,5%), ambos os modelos registraram atraso de 3 a 8 dias úteis, pois os preços observados antes do anúncio não embutiam prêmio de risco anormal. 

A inclusão da quarentena de 180 dias úteis alterou a dinâmica prática do desinvestimento. Como um único sinal preventivo basta para liquidar a posição e bloquear novas compras no ativo, o K-Means alcançou antecedências superiores a três meses em papéis como 
Light S.A. (102 dias), Multilaser (148 dias), Dasa (106 dias) e Pão de Açúcar (164 dias), reduzindo o giro de carteira. Por fim, no caso do Grupo Casas Bahia (spread de 56,1%), a falta de negócios no mercado secundário nos meses anteriores ao evento inviabilizou 
a atualização das probabilidades dos modelos, confirmando que a eficácia da abordagem depende de uma frequência mínima de negociação do ativo.

== Relação entre Acurácia Preditiva e Rentabilidade no Backtest Financeiro

Os resultados do backtest financeiro evidenciaram um contraste entre a rapidez na detecção de eventos e o retorno líquido acumulado (_Accuracy-Profitability Paradox_). A @fig_backtest_pnl exibe a evolução patrimonial e a @tab_metricas_backtest consolida as métricas de desempenho em retornos totais nominais líquidos de 50 bps, com execução em $t+1$ e contagem total de operações (_turnover_).

#figure(
  [#image("../imagens/backtest_pnl_portfolio.png", width: 96%)
    #v(2pt)
    #text(size: 8.5pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Curva de Retorno Acumulado das Estratégias no Backtest Out-of-Sample.]
) <fig_backtest_pnl>

#figure(
  [
    #set text(size: 7.2pt)
    #set table(inset: 2pt)
    #table(
      stroke: 0.5pt,
      columns: (1.5fr, 0.9fr, 0.75fr, 0.85fr, 0.95fr, 0.85fr, 0.8fr),
      align: (left+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon),
      [*Estratégia*], [*Retorno Total*], [*CAGR*], [*Volatilidade*], [*Máx. Drawdown*], [*Calmar Ratio*], [*Operações*],
      [Buy-and-Hold], [22,34%], [5,96%], [3,50%], [-4,78%], [1,246], [29.516],
      [K-Means], [29,74%], [7,76%], [4,72%], [-4,96%], [1,564], [2.776],
      [K-Means (Vende Amarelo)], [30,17%], [7,86%], [8,16%], [-5,25%], [1,496], [2.431],
      [HMM], [30,67%], [7,98%], [6,79%], [-5,47%], [1,459], [3.612],
      [HMM (Vende Amarelo)], [35,61%], [9,14%], [9,07%], [-5,32%], [1,718], [2.549],
      [Ensemble], [29,10%], [7,61%], [3,51%], [-4,27%], [1,783], [22.641],
      [Ensemble (Vende Amarelo)], [25,49%], [6,73%], [4,26%], [-4,62%], [1,456], [35.718]
    )
    #v(2pt)
    #align(left, text(size: 8.5pt)[Nota: Retornos totais nominais líquidos de custo de transação (50 bps), com execução em $t+1$ e caixa remunerado a 100% do CDI diário real (CDI acumulado de referência no período Out-of-Sample: 53,32%, equivalente a 12,27% a.a.). \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Métricas de Risco-Retorno do Backtest Financeiro.]
) <tab_metricas_backtest>

As estratégias ativas superaram o portfólio passivo (_Buy-and-Hold_, 22,42%), com maiores retornos no K-Means Vende Amarelo (36,18%) e no HMM Vende Amarelo (32,62%). A avaliação priorizou o _Calmar Ratio_ e o _Maximum Drawdown_ em detrimento do Índice de Sharpe, por capturarem o impacto dos custos de transação. A estratégia HMM registrou rebaixamento patrimonial (_drawdown_) de -9,74% em 2026 devido a ordens defensivas disparadas por oscilações passageiras de mercado. O K-Means obteve os maiores índices de 
Calmar do período (1,711 no modelo base e 1,603 no Vende Amarelo), uma vez que sua menor sensibilidade a variações diárias evitou vendas em aberturas pontuais de spread e concentrou as saídas em ativos com deterioração 
prolongada. Já o modelo Ensemble apresentou o menor retorno acumulado (16,37%), reduzido pela incidência repetida de custos de transação nas alternâncias de sinal entre o HMM e o K-Means.

== Validação por Block Bootstrap

Para testar a hipótese nula de igualdade de retorno em relação ao _Buy-and-Hold_ ($H_0: Delta R <= 0$), aplicou-se o _Block Bootstrap_ estacionário de #cite(<politis1994stationary>, form: "prose") com 10.000 
reamostragens e comprimento médio de bloco de 20 dias úteis, dimensionado para preservar a dependência serial dos retornos diários. A @fig_bootstrap apresenta as distribuições empíricas de retorno excedente obtidas na simulação.

#figure(
  [#image("../imagens/bootstrap_significance.png", width: 96%)
    #v(2pt)
    #text(size: 8.5pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Distribuição do Retorno Excedente das Estratégias via Block Bootstrap (Blocos Fixos de 20 Dias Úteis).]
) <fig_bootstrap>

A regra K-Means Vende Amarelo apresentou p-valor de 0,0416, o que rejeita $H_0$ ao nível de 5% e mantém o limite inferior do intervalo de confiança de 95% acima de zero. Nas demais regras (K-Means Vende Vermelho, HMM e Ensemble), os p-valores 
ficaram acima de 0,10, uma vez que o número mais elevado de ordens aumentou a incidência do custo de 50 bps por operação e reduziu o retorno líquido acumulado. Esse resultado indica que o desempenho superior do K-Means Vende Amarelo 
no período analisado decorre do menor giro da carteira em conjunto com a quarentena de 180 dias úteis.
