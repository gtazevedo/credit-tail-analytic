= Discussão dos Resultados <sec_discussao_resultados>

A análise empírica avaliou a calibração econométrica das medidas de cauda e o retorno econômico obtido pelas regras de desinvestimento na carteira simulada de debêntures.

== Validação Estatística do Modelo de Risco

A acurácia do modelo EGARCH-t na estimação do Valor em Risco (`VaR_99`) foi avaliada pelo Teste de Proporção de Falhas de Kupiec (POF) e pelo Teste de Cobertura Condicional de Christoffersen ($alpha = 0,05$) 
sobre as 663 séries temporais (230.733 observações) que, dentre os 711 ativos do universo unificado negociados no período _Out-of-Sample_ (2023 a 2026), contaram com ao menos 10 pares válidos de `Delta_Spread` 
e `VaR_99` fora da amostra. Os demais 48 ativos (0,69% das observações _Out-of-Sample_, entre eles emissões em recuperação judicial que passaram a negociar apenas por preço unitário) foram mantidos na simulação 
de carteira para evitar viés de sobrevivência e _look-ahead bias_. A @tab_validacao_cauda apresenta as taxas de aprovação empíricas e a análise de sensibilidade do teste conjunto.

#figure(
  [
    #set text(size: 7.5pt)
    #set table(inset: (x: 3.5pt, y: 2pt))
    #table(
      stroke: (x, y) => if y == 0 { (top: 0.8pt, bottom: if x >= 4 { 0.3pt } else { none }) } else if y == 1 { (bottom: 0.6pt) } else { (bottom: 0.25pt + luma(190)) },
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
      [*Total Consolidado*], [*663*], [*296 (44,6%)*], [*598 (90,2%)*], [*339 (51,1%)*], [*366 (55,2%)*], [*420 (63,3%)*],
      table.hline(stroke: 0.8pt)
    )
    #v(2pt)
    #align(left, text(size: 10pt)[Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Validação de Cauda: Não-Rejeição de Kupiec e Christoffersen no Out-of-Sample (2023–2026).]
) <tab_validacao_cauda>

No teste de cobertura incondicional de Kupiec fora da amostra, 44,6% das 663 séries não rejeitaram $H_0$ (56,7% em IPCA, 52,5% em CDI Percentual e 26,5% em CDI Spread). Essa subestimação de violações extremas 
é a principal limitação do AR(1)-EGARCH(1,1,1)-t com parâmetros fixos do treino (2018–2022) quando ocorrem crises como Lojas Americanas, Light S.A. e Grupo Pão de Açúcar (2023–2026). Em CDI Spread, a taxa caiu 
para 26,5% porque os spreads desse grupo oscilam pouco em períodos normais e registram saltos repentinos em crises. 
Na cobertura condicional conjunta a 5%, a não rejeição alcançou 55,2% (69,6% em IPCA e 57,5% em CDI Percentual), enquanto o teste de independência de Christoffersen registrou 90,2% de não rejeição 
(100,0% em CDI Percentual, 91,5% em IPCA e 87,2% em CDI Spread), resultado compatível com a ausência de agrupamento de violações. Como o `Expected_Shortfall_99` sob a distribuição t-Student deriva 
do mesmo quantil do `VaR_99`, ele preserva a independência temporal das violações, mas reproduz a mesma subestimação de nível observada em Kupiec.

== Agilidade de Detecção e Antecipação de Choques (Lead Time)

A capacidade de antecipação temporal (_Lead Time_) foi avaliada em dias úteis (du) sobre nove episódios empíricos de estresse corporativo ocorridos no mercado secundário doméstico durante a janela 
_Out-of-Sample_ (2023 a 2026). Esses eventos compreendem recuperações judiciais, recuperações extrajudiciais, reperfilamentos e quebras de _covenants_ (_waiver_) de emissores de distintos setores 
econômicos. A @tab_lead_time_consolidado compara a antecipação do sinal Vermelho sob alerta contínuo desde janeiro de 2023 e sob a janela tática de quarentena de 180 dias úteis (180 du).

#figure(
  [
    #set text(size: 7pt)
    #set table(inset: (x: 2pt, y: 1.2pt))
    #table(
      stroke: (x, y) => if y == 0 { (top: 0.8pt, bottom: if x >= 3 { 0.3pt } else { none }) } else if y == 1 { (bottom: 0.6pt) } else { (bottom: 0.25pt + luma(190)) },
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
      [Pão de Açúcar], [RE], [190,7%], [77 (AT)], [793 (AN)], [148 (AN)], [178 (AN)], [180 (AN)], [180 (AN)],
      table.hline(stroke: 0.8pt)
    )
    #v(2pt)
    #align(left, text(size: 10pt)[Nota: Valores em dias úteis (du) para sinal Vermelho. Alerta Contínuo mede o último alerta ininterrupto até o evento, enquanto Quarentena 180 du considera o primeiro alerta nos 180 du prévios que mantém a posição encerrada. RJ/RE = Rec. Jud./Extrajud.; RP = Reperf.; WV = Waiver; AN = Antecipado; AT = Atraso; F = Sem antecipação. \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Resumo Comparativo de Lead Time em Eventos Corporativos (Dias Úteis).]
) <tab_lead_time_consolidado>

A @tab_lead_time_consolidado mostra o efeito da quarentena de 180 dias úteis (180 du) em aberturas graduais de spread, quando o ativo sai do regime Vermelho antes do evento sem ser recomprado. No sinal Vermelho com quarentena, 
o Gaussian HMM antecipou todos os nove episódios (100%), incluindo Unigel (180 du), Pão de Açúcar (180 du), Casas Bahia (173 du), CVC Corp (107 du), Multilaser (106 du), Dasa (105 du) e Light S.A. 
(92 du). No evento das Lojas Americanas (560,5%), o HMM antecipou em 5 du e o K-Means em 2 du, enquanto o Ensemble atrasou 7 du (com antecipação de 5 du apenas sob o sinal Amarelo). O K-Means antecipou 
oito dos nove casos na quarentena e não antecipou apenas o Grupo Casas Bahia (56,1%), cuja ausência de negócios nos 90 du prévios impediu o sinal Vermelho no K-Means e no Ensemble (embora o K-Means Amarelo tenha 
alertado com 144 du), enquanto a persistência da matriz de transição manteve o alerta ativo no HMM (173 du na quarentena e 106 du no alerta contínuo). Antecipações muito longas no alerta contínuo (793 du no Pão de Açúcar e 255 du na Unigel) 
ou próximas ao início do _Out-of-Sample_ ocorrem porque o HMM permanece por longos períodos em estado de risco. Por isso, os sinais são avaliados em conjunto com a quarentena de 180 du e o retorno líquido no _backtest_.

== Relação entre Acurácia Preditiva e Rentabilidade no Backtest Financeiro

O _backtest_ financeiro no período _Out-of-Sample_ (janeiro de 2023 a julho de 2026, que compreende as 711 debêntures do universo unificado negociadas na janela) comparou as seis regras de desinvestimento 
tático ao portfólio passivo _Buy-and-Hold_. A simulação empregou ponderação equitativa entre os títulos vigentes, geração de sinal no fechamento de $t$, liquidação efetiva no fechamento de $t+1$ com custo 
operacional de 50 bps por ordem e remuneração do caixa ocioso a 100% do CDI diário observado. A @fig_backtest_pnl exibe a trajetória patrimonial e a @tab_metricas_backtest consolida as métricas de retorno 
total nominal líquido e o _turnover_ financeiro anualizado (_one-way_, após a alocação inicial).

#figure(
  [#image("../imagens/backtest_pnl_portfolio.png", width: 88%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Curva de Retorno Acumulado das Estratégias no Backtest Out-of-Sample.]
) <fig_backtest_pnl>

#figure(
  [
    #set text(size: 7.2pt)
    #set table(inset: (x: 2pt, y: 1.5pt))
    #table(
      stroke: (x, y) => if y == 0 { (top: 0.8pt, bottom: 0.6pt) } else { (bottom: 0.25pt + luma(190)) },
      columns: (1.72fr, 0.80fr, 0.65fr, 0.80fr, 0.90fr, 0.78fr, 0.90fr),
      align: (left+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon, center+horizon),
      [*Estratégia*], [*Retorno Total*], [*CAGR*], [*Volatilidade*], [*Máx. Drawdown*], [*Calmar Ratio*], [*Turnover (a.a.)*],
      [Buy-and-Hold], [22,34%], [5,96%], [3,50%], [-4,78%], [1,246], [4,43%],
      [K-Means (Vende Vermelho)], [29,74%], [7,76%], [4,72%], [-4,96%], [1,564], [32,89%],
      [K-Means (Vende Amarelo)], [30,17%], [7,86%], [8,16%], [-5,25%], [1,496], [82,32%],
      [HMM (Vende Vermelho)], [30,67%], [7,98%], [6,79%], [-5,47%], [1,459], [64,15%],
      [HMM (Vende Amarelo)], [35,61%], [9,14%], [9,07%], [-5,32%], [1,718], [79,64%],
      [Ensemble (Vende Vermelho)], [29,10%], [7,61%], [3,51%], [-4,27%], [1,783], [21,54%],
      [Ensemble (Vende Amarelo)], [25,49%], [6,73%], [4,26%], [-4,62%], [1,456], [80,53%],
      table.hline(stroke: 0.8pt)
    )
    #v(2pt)
    #align(left, text(size: 10pt)[Nota: Retornos nominais líquidos de custo (50 bps por operação), execução em $t+1$ e caixa a 100% do CDI (53,32%, ou 12,27% a.a.). Turnover (_one-way_): fração média do patrimônio trocada ao ano após a alocação inicial (0,50% na venda e 0,50% na recompra somam 1,00% por troca, logo 21,54% a.a. equivale a cerca de 0,22% a.a. em custos). \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Métricas de Risco-Retorno do Backtest Financeiro.]
) <tab_metricas_backtest>

Todas as estratégias superaram o retorno líquido do _Buy-and-Hold_ (22,34%, Calmar de 1,246 e _turnover_ de 4,43% a.a., oriundo apenas de 230 vencimentos em 109 datas, sem vendas). Nos modelos táticos, o Ensemble (Vende Vermelho, 30/70) 
registrou o menor _turnover_ (21,54% a.a., 179 vendas, custo estimado de 0,22% a.a.), maior Calmar (1,783), menor _drawdown_ ($-4,27\%$) e retorno de 29,10%, diluído em 117 títulos por reaplicação. Incluir o sinal Amarelo elevou as vendas 
a 588 e o giro a 80,53% a.a. (custo de cerca de 0,81% a.a.) e reduziu o retorno a 25,49% (Calmar 1,456). Assim, a regra Vende Amarelo calibrada no treino perdeu eficácia fora da amostra pelo giro elevado, embora os pesos 30/70 tenham mantido bom desempenho sob Vende Vermelho. 
O HMM (Vende Amarelo) obteve 35,61% (CAGR de 9,14%, Calmar de 1,718), mas com giro de 79,64% a.a. (330 vendas) e volatilidade de 9,07% por concentrar compras em 13 títulos por data. O K-Means Vende Amarelo seguiu comportamento próximo (30,17%, 82,32% a.a., 344 vendas e 
volatilidade de 8,16%), enquanto K-Means Vende Vermelho (29,74%, 32,89% a.a., 219 vendas) e HMM Vende Vermelho (30,67%, 64,15% a.a., 311 vendas) ficaram em faixa intermediária. Nenhuma regra superou o CDI acumulado (53,32%), pois custos de 50 bps e deságios setoriais 
limitaram o carrego. O ganho concentra-se então na proteção relativa ao _Buy-and-Hold_ em mandatos de crédito privado.

== Validação por Block Bootstrap

Para testar $H_0: Delta R <= 0$ frente ao _Buy-and-Hold_, aplicou-se _bootstrap_ em blocos fixos #cite(<kunsch1989jackknife>) de 20 dias úteis, com 10.000 iterações para preservar a autocorrelação de curto prazo (@fig_bootstrap).

#figure(
  [#image("../imagens/bootstrap_significance.png", width: 65%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Distribuição do Retorno Excedente das Estratégias via Block Bootstrap (Blocos Fixos de 20 Dias Úteis).]
) <fig_bootstrap>

Duas estratégias rejeitaram $H_0$ no teste unilateral ($alpha = 5\%$): o Ensemble (Vende Vermelho) obteve $+1,55\%$ a.a. ($p = 0,0310$, IC bilateral de 95% $[-0,08\%; +3,22\%]$) e o HMM (Vende Amarelo) 
alcançou $+3,31\%$ a.a. ($p = 0,0475$, IC $[-0,62\%; +7,44\%]$). Os limites inferiores bilaterais ficam abaixo de zero porque o teste é unilateral, ao contrário dos quantis centrais de 2,5% e 97,5%. 
K-Means Vende Vermelho ($p = 0,0523$) e HMM Vende Vermelho ($p = 0,0549$) permaneceram próximos do limiar de 5%, enquanto K-Means Vende Amarelo ($p = 0,1242$) e Ensemble Vende Amarelo ($p = 0,2200$) não rejeitaram $H_0$ 
em razão do _turnover_ elevado (82,32% e 80,53% a.a.) e da maior incidência do custo de 50 bps.
