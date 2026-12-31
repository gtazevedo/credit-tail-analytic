#pagebreak(weak: true)
= Canvas Analítico <sec_canvas_analitico>

Apresenta-se o Canvas Analítico do projeto, estruturado em doze blocos estratégicos que sintetizam a formulação do problema, as bases de dados, 
as técnicas estatísticas aplicadas e os resultados esperados.

#v(0.2cm)

#let card(title, content) = block(
  stroke: 0.7pt + rgb(170, 190, 215),
  radius: 4pt,
  inset: (x: 8pt, y: 7pt),
  width: 100%,
  height: 4.2cm,
  fill: rgb(250, 252, 255),
  [
    #block(below: 4pt, text(size: 8.5pt, weight: "bold", fill: rgb(15, 45, 95))[#title])
    #set text(size: 7.2pt)
    #show raw: set text(size: 6.8pt)
    #set par(leading: 0.45em, justify: false, first-line-indent: 0pt)
    #align(top + left)[#content]
  ]
)

#grid(
  columns: (1fr, 1fr, 1fr),
  column-gutter: 6pt,
  row-gutter: 5pt,
  align: top + left,
  
  card("1. Problema de Negócio", [
    Baixa liquidez e assimetria de retornos no mercado secundário de debêntures. Modelos tradicionais de risco (GARCH contínuo e VaR paramétrico) têm baixa aderência diante de saltos discretos e deságios elevados em eventos de cauda.
  ]),
  card("2. Objetivo Analítico", [
    Classificar regimes latentes de risco de crédito (Verde, Amarelo e Vermelho) e antecipar choques patrimoniais por meio de aprendizado de máquina não supervisionado com modelagem temporal.
  ]),
  card("3. Justificativa", [
    Atrasos na detecção de deterioração de crédito dificultam a venda de posições em mercados pouco líquidos. Alertas antecipados reduzem perdas antes do agravamento do evento de crédito.
  ]),

  card("4. Stakeholders", [
    Gestores de fundos de crédito privado, analistas de risco corporativo, comitês de alocação de ativos e tesourarias institucionais.
  ]),
  card("5. Variável-alvo (Target)", [
    Regime latente de risco de crédito do ativo, classificado em Verde (Baixo Risco), Amarelo (Alerta) e Vermelho (Crise).
  ]),
  card("6. Variáveis de Entrada", [
    13 variáveis candidatas derivadas de spread, volatilidade e cauda. Trio selecionado para agrupamento: `Taxa_ZScore` (60d), `Expected_Shortfall_99` e `ES_Lag5_Diff`. Variáveis intradiárias descartadas ex-ante.
  ]),

  card("7. Fontes de Dados", [
    Prévias públicas de negociação do sistema REUNE da ANBIMA, dados cadastrais via portal Debentures.com.br e séries macroeconômicas (CDI e IPCA) obtidas do Banco Central do Brasil por meio do pacote `python-bcb`.
  ]),
  card("8. Técnicas Estatísticas / ML", [
    AR(1)-EGARCH(1,1,1)-t; winsorização 1%/99% e `RobustScaler` no treino; K-Means com Borda Count; Gaussian HMM com regularização de Laplace e filtragem causal no Out-of-Sample; Ensemble (30% HMM e 70% K-Means).
  ]),
  card("9. Métricas de Avaliação", [
    Testes de Kupiec POF e Christoffersen (VaR 99%); Lead Time em dias úteis (quarentena 180 du); retorno nominal líquido, Calmar Ratio, _turnover_ financeiro anualizado e bootstrap em blocos fixos de 20 du.
  ]),

  card("10. Entregáveis", [
    Pacote Python modular (`credit_tail_analytics`), pipeline de dados automatizado, base histórica tratada, relatórios analíticos de backtest e repositório de código aberto.
  ]),
  card("11. Impacto Esperado", [
    Redução de perdas em eventos de estresse corporativo com liquidação em $t+1$, controle dos custos de rotatividade da carteira e retorno acumulado nominal líquido superior ao Buy-and-Hold, com maior Calmar Ratio validado por bootstrap.
  ]),
  card("12. Restrições e Riscos", [
    Escassez de negociações diárias na maioria dos ativos, principalmente em períodos de estresse, custos operacionais de rotatividade (50 bps) e alternância excessiva entre estados (flickering).
  ])
)

#pagebreak(weak: true)
