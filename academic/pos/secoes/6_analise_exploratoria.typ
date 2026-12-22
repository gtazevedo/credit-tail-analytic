= Análise e Exploração dos Dados <sec_analise_exploratoria>

A análise exploratória avaliou o comportamento empírico dos spreads e testou premissas estatísticas necessárias para fundamentar a modelagem econométrica e subsidiar o diagnóstico de estacionariedade e 
a seleção do subconjunto de variáveis para os algoritmos de agrupamento.

== Propriedades Estatísticas e Diagnóstico de Cauda

As séries históricas de retornos de spread exibem desvios elevados em relação à normalidade. No período _In-Sample_, as variações diárias (`Delta_Spread`) apresentaram excesso de curtose de $6.926,07$ 
e indicam eventos extremos e caudas pesadas incompatíveis com a hipótese gaussiana. A variável padronizada `Taxa_ZScore`, obtida pelo filtro causal de 60 dias, reduziu o excesso de curtose para $1,06$ 
na série bruta e para $-0,10$ após a winsorização. A @tab_descritiva apresenta as estatísticas descritivas das variáveis de entrada e de referência no período _In-Sample_ (2018 a 2022), antes e depois da 
winsorização bilateral nos percentis 1% e 99%.

#figure(
  [
    #set text(size: 7.5pt)
    #set table(inset: 2.2pt)
    #show raw: set text(size: 7pt)
    #table(
      stroke: (x, y) => if y == 0 { (top: 0.8pt, bottom: 0.6pt) } else { (bottom: 0.25pt + luma(190)) },
      columns: (auto, 1fr, 1.2fr, 1.1fr, 1fr, 1fr, 1.3fr, 1.1fr),
      align: (left + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon, center + horizon),
      [*Variável*], [*Média*], [*Desv.*\ *Padrão*], [*Mediana*], [*Q1 (25%)*], [*Q3 (75%)*], [*Assimetria*], [*Exc.*\ *Curtose*],
      [`Taxa_ZScore` (bruta)], [0,117], [1,258], [0,000], [−0,770], [0,934], [0,44], [1,06],
      [`Taxa_ZScore` (wins. 1%/99%)], [0,114], [1,216], [0,000], [−0,770], [0,934], [0,32], [−0,10],
      [`Expected_Shortfall_99` (bruta)], [15,452], [250,686], [0,974], [0,593], [1,631], [36,10], [2.047,05],
      [`Expected_Shortfall_99` (wins. 1%/99%)], [1,849], [6,170], [0,974], [0,593], [1,631], [15,05], [260,81],
      [`ES_Lag5_Diff` (bruta)], [0,038], [226,969], [−0,001], [−0,179], [0,162], [−0,50], [5.266,99],
      [`ES_Lag5_Diff` (wins. 1%/99%)], [0,041], [1,844], [−0,001], [−0,179], [0,162], [3,73], [151,15],
      [`Volatilidade_EGARCH` (bruta)], [6,629], [106,709], [0,303], [0,203], [0,472], [30,43], [1.449,89],
      [`Volatilidade_EGARCH` (wins. 1%/99%)], [0,613], [2,060], [0,303], [0,203], [0,472], [13,71], [217,82],
      table.hline(stroke: 0.8pt)
    )
    #v(2pt)
    #align(left, text(size: 10pt)[Nota: Amostra In-Sample com $n = 206.713$ observações (2018 a 2022); `Taxa_ZScore` é adimensional e volatilidade/cauda estão em pontos percentuais (p.p.) de spread anualizado. `Delta_Spread` ($n = 201.694$) apresenta excesso de curtose de 6.926,07. \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Estatísticas Descritivas das Variáveis de Entrada e Referência no Período In-Sample (2018 a 2022).]
) <tab_descritiva>

O afastamento entre médias e medianas nas variáveis de volatilidade e cauda quantifica a assimetria gerada por variações discretas e pouco frequentes nas cotações. A winsorização bilateral nos percentis 1% e 99% reduziu o 
excesso de curtose de `Expected_Shortfall_99` de $2.047,05$ para $260,81$ e o de `ES_Lag5_Diff` de $5.266,99$ para $151,15$ e atenuou a influência de observações extremas sobre a formação dos agrupamentos. As métricas 
`VaR_99` e `Expected_Shortfall_99` adotam convenção de sinal positivo (valores maiores ou iguais a zero), pois mensuram a perda esperada decorrente da abertura adversa do spread na cauda superior de `Delta_Spread`. A variável 
`Taxa_ZScore` apresenta excesso de curtose moderado ($1,06$ na série bruta e $-0,10$ na série winsorizada), situado no intervalo $[-2, +2]$ indicado por #cite(<hair2010multivariate>, form: "prose") para premissas de normalidade 
assintótica e facilita a convergência na estimação das matrizes de covariância do HMM.

== Teste de Estacionariedade dos Spreads (ADF)

A modelagem de volatilidade condicional pressupõe séries estacionárias em covariância. Aplicou-se o Teste de Dickey-Fuller Aumentado (ADF) com intercepto e defasagens selecionadas pelo critério AIC no período _In-Sample_ 
(@tab_funil_amostral). Dentre os 923 ativos do universo unificado, 896 atingiram ao menos 30 observações em nível (`Taxa_Ativo`) e 889 mantiveram o mínimo de 30 observações após a primeira diferença (`Delta_Spread`), 
uma vez que 7 séries situadas exatamente no limiar de 30 pregões perderam uma observação na diferenciação. A @tab_adf apresenta os resultados em `Delta_Spread` por indexador ($alpha = 5\%$).

#figure(
  [
    #set text(size: 8pt)
    #set table(inset: 2.2pt)
    #table(
      stroke: (x, y) => if y == 0 { (top: 0.8pt, bottom: 0.6pt) } else { (bottom: 0.25pt + luma(190)) },
      columns: (1.5fr, 1fr, 1.2fr, 1fr, 1.2fr),
      align: center + horizon,
      [*Indexador*], [*Total*], [*Estacionárias (Delta Spread)*], [*Taxa (%)*], [*Spread Bruto*],
      [CDI Percentual], [115], [110], [95,7%], [Não-Estacionário],
      [CDI Spread], [353], [324], [91,8%], [Não-Estacionário],
      [IPCA], [417], [408], [97,8%], [Não-Estacionário],
      [Pré-Fixado], [4], [4], [100,0%], [Não-Estacionário],
      [*Total*], [*889*], [*846*], [*95,2%*], [*Não-Estacionário*],
      table.hline(stroke: 0.8pt)
    )
    #v(2pt)
    #align(left, text(size: 10pt)[Nota: "Não-Estacionário" indica o resultado predominante em nível (`Taxa_Ativo`), observado em 86,0% das 896 séries válidas. \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Resultados do Teste ADF ($alpha = 5\%$) por Indexador.]
) <tab_adf>

Em nível (`Taxa_Ativo`), 86,0% das 896 séries avaliadas (771) apresentaram não estacionariedade. Após a primeira diferença (`Delta_Spread`), 95,2% das 889 séries válidas (846) rejeitaram $H_0$ ao nível de 5% e confirmaram 
a estacionariedade requerida pela modelagem EGARCH. Os 4,8% restantes (43 séries) concentram títulos com histórico reduzido e negociação esparsa. A categoria CDI Percentual compreende 115 séries (95,7% estacionárias após a 
conversão em spread equivalente) e constitui estrato específico na clusterização (`CDI_Percentual`), separado de `CDI_Spread` e `IPCA`, visto que sua remuneração oscila em percentual do DI em vez de spread aditivo. Já
as 4 séries prefixadas (850 observações, 0,41% do treino), embora estratificadas no ajuste dos modelos, não são detalhadas na validação diagnóstica de $k$ por baixa representatividade amostral.

== Seleção de Variáveis por Contagem de Borda

A definição do subconjunto avaliou 13 candidatas de nível relativo (`Taxa_ZScore`, `Taxa_Ajustada_Prazo`), volatilidade e cauda (`Volatilidade_EGARCH`, `VaR_99`, `Expected_Shortfall_99`, `Delta_ES_99`, `Log_Ret_ES_99`, `ES_Accel_21d`, 
`ES_ZScore_60d`, `ES_Lag5_Diff`, `Shock_Padronizado`) e preço ou espaçamento (`PU_Drawdown_60d`, `Log_Gap_Dias`) no _In-Sample_. Excluíram-se _ex-ante_ `Spread_Range_Intraday` e `Spread_Skew_Intraday` pela 
incidência de valores iguais a zero (29,12% no treino, 39,05% na Faixa 3 e 64.103 registros preenchidos com `Taxa_Ativo`) e pela ambiguidade entre pregões de baixa dispersão e negócio único (46,32% de zeros em $|Delta S| >= P_(95)$ e 51,42% em $|Delta S| >= P_(99)$), além de `Spread_Equivalente` (viés nominal) e `Score_Liquidez` (viés de porte). A partição foi avaliada por três métricas:

1. *Índice Silhouette* (_Silhouette Score_) #cite(<rousseeuw1987silhouettes>): mede a coesão intra-_cluster_ frente à separabilidade inter-_cluster_ em $[-1, 1]$, em que valores maiores denotam agrupamentos densos e bem delimitados;
2. *Índice Davies-Bouldin* #cite(<davies1979cluster>): avalia a razão entre a dispersão intra-_cluster_ e a distância euclidiana entre centroides, em que valores menores indicam maior separação relativa entre grupos;
3. *Índice Calinski-Harabasz* #cite(<calinski1974dendrite>): expressa a razão entre a variância inter-_cluster_ e intra-_cluster_ ponderada pelos graus de liberdade, em que magnitudes superiores refletem maior separação entre grupos.

Para evitar redundância geométrica, exigiram-se duas restrições no período de treino, consistentes em correlação de Pearson $|r| < 0,70$ entre qualquer par de variáveis (critério que 
impede a inclusão simultânea de `VaR_99` com `Expected_Shortfall_99`, cujo $r = 0,9941$, e de `Volatilidade_EGARCH` com `Expected_Shortfall_99`, com $r = 0,9862$) e na presença obrigatória de ao menos uma métrica de nível de risco 
(`Volatilidade_EGARCH`, `VaR_99` ou `Expected_Shortfall_99`). Para mitigar divergências de ordenação entre as três métricas individuais, os 30 subconjuntos válidos ($K in \{2, 3\}$) foram agregados pelo Método de Borda (_Borda Count_) #cite(<borda1781>)#cite(<ho1994decision>)#cite(<saeys2008robust>) após 
transformação logarítmica ($ln(1 + x)$) do Calinski-Harabasz, sem pesos arbitrários.

#figure(
  [#image("../imagens/feature_selection_ranking.png", width: 100%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Ordenação dos 5 Principais Subconjuntos de Variáveis pelo Método de Contagem de Borda (entre 30 Válidos).]
) <fig_feature_selection>

O trio adotado (`Taxa_ZScore`, `Expected_Shortfall_99` e `ES_Lag5_Diff`) classificou-se em segundo lugar geral na Contagem de Borda (73 pontos, superado apenas por `Taxa_ZScore`, `Volatilidade_EGARCH` e `PU_Drawdown_60d`, com 76 pontos) e em primeiro entre os subconjuntos restritos ao domínio de spread e cauda (@fig_feature_selection). A escolha apoiou-se exclusivamente em critérios 
_In-Sample_ e teóricos _ex-ante_, uma vez que o trio alcançou o menor Índice Davies-Bouldin de todo o experimento (0,5180, ante 0,5772 do primeiro colocado), manteve Silhouette elevado (0,7439) e baixa correlação interna ($|r| <= 0,324$), e isolou o risco de crédito de oscilações de preço unitário ligadas à curva de juros (_duration_), a amortizações e a pagamentos de cupons presentes no PU bruto de `PU_Drawdown_60d`. A adoção de `Expected_Shortfall_99` frente 
à volatilidade isolada e ao `VaR_99` (quinto lugar, 67 pontos) seguiu a propriedade de coerência de risco demonstrada por #cite(<artzner1999>, form: "prose") e Acerbi e Tasche (#cite(<acerbi2002>, form: "year")).

== Implementação em Código-Fonte

A rotina de agregação por Contagem de Borda (`feature_selection.py`) quantifica o poder de separação:

```python
# Agregação determinística de Borda sobre métricas de partição (feature_selection.py)
r_sil, r_dbi = df['Silhouette_Score'].rank(ascending=False), df['Davies_Bouldin'].rank(ascending=True)
r_ch = pd.Series(np.log1p(df['CH_Score'].fillna(0))).rank(ascending=False)
df['Borda_Score'] = (n + 1 - r_sil) + (n + 1 - r_dbi) + (n + 1 - r_ch)
ranking_borda = df.sort_values('Borda_Score', ascending=False).reset_index(drop=True)
```
