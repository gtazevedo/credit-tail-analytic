= Processamento/Tratamento de Dados <sec_processamento>

O tratamento dos dados reduz distorções causadas pela baixa liquidez e padroniza os diferentes indexadores contratuais. A base foi dividida em dois intervalos 
complementares, sendo o primeiro, _In-Sample_ (02/01/2018 a 30/12/2022), utilizado para calibração econométrica e inferência de regimes, e o segundo _Out-of-Sample_ 
(02/01/2023 a 10/07/2026), para validação preditiva e simulação tática.

== Divisão Temporal e Filtro de Iliquidez

No sistema REUNE/ANBIMA, o volume financeiro diário divide-se em três faixas ordinais (Faixa 1 acima de R\$ 5 milhões, Faixa 2 entre R\$ 1 milhão e R\$ 5 milhões e Faixa 3 até R\$ 1 milhão). Aplicou-se um filtro transversal único a todo o estudo, o qual excluiu títulos com 95% ou mais dos pregões _In-Sample_ na Faixa 3 e 
a debênture RDVT11 por variações decorrentes de sua recuperação judicial. Após validar prazo residual positivo ($"DU" > 0$), o critério suprimiu 41 ativos (3.753 observações) e consolidou 923 debêntures (455.460 observações), sendo 206.713 
registros _In-Sample_ (923 ativos, 03/01/2018 a 30/12/2022 após diferenciação) e 248.747 _Out-of-Sample_ (711 ativos desse universo negociados entre 02/01/2023 e 10/07/2026. Os outros 212 venceram ou não registraram negócios após 2022, 
sem inclusão de novas emissões na janela de teste). Os procedimentos estatísticos e a simulação financeira operam exclusivamente sobre subconjuntos dessa mesma base conforme o histórico mínimo exigido em cada etapa (@tab_funil_amostral). 
Os registros diários na Faixa 3 dos ativos mantidos na base foram preservados, pois a queda de liquidez precede crises e sua remoção eliminaria 58,3% a 100,0% das observações nos 90 dias pré-evento (100,0% em Casas Bahia, 80,3% em 
Pão de Açúcar, 68,3% na Multilaser e 63,8% na Light S.A.).

#figure(
  [
    #set text(size: 7.5pt)
    #set table(inset: 2pt)
    #table(
      stroke: (x, y) => if y == 0 { (top: 0.8pt, bottom: 0.6pt) } else { (bottom: 0.25pt + luma(190)) },
      columns: (1.55fr, 0.95fr, 2.25fr, 0.45fr),
      align: (left + horizon, center + horizon, left + horizon, center + horizon),
      [*Etapa do Estudo*], [*Janela*], [*Critério de Elegibilidade*], [*Ativos*],
      [Universo unificado pós-filtro], [In-Sample (2018–2022)], [Exclusão de 41 ativos ($>=$ 95% Faixa 3 IS, RDVT11 e $"DU" > 0$)], [923],
      [Teste ADF em nível (`Taxa_Ativo`)], [In-Sample], [Ao menos 30 observações válidas em nível ($-27$ ativos)], [896],
      [Teste ADF em `Delta_Spread`], [In-Sample], [Ao menos 30 observações após 1ª diferença ($-7$ no limiar)], [889],
      [Seleção GARCH e resíduos], [In-Sample], [Ao menos 50 observações válidas de `Delta_Spread`], [772],
      [Simulação financeira (_Backtest_)], [Out-of-Sample (2023–2026)], [Ativos do universo negociados na janela ($-212$ encerrados)], [711],
      [Kupiec e Christoffersen (`VaR_99`)], [Out-of-Sample], [Ao menos 10 observações válidas de `VaR_99` ($-48$ ativos)], [663],
      table.hline(stroke: 0.8pt)
    )
    #v(2pt)
    #align(left, text(size: 10pt)[Nota: O universo unificado soma 455.460 observações (206.713 In-Sample e 248.747 Out-of-Sample), sem inclusão de novas emissões na janela de teste. \ Fonte: Elaborado pelo autor (2026).])
  ],
  caption: [Composição e Critérios de Elegibilidade Amostral por Etapa do Estudo.]
) <tab_funil_amostral>

== Harmonização de Taxas e Engenharia de Atributos <subcap_processamento>

A base compreende debêntures indexadas a percentual do CDI, DI+, IPCA+ e taxas prefixadas. Em títulos referenciados a percentual do CDI, a taxa foi convertida em spread equivalente anual sobre a taxa livre de risco ($S_t$). 
Em contratos IPCA+ e DI+, a taxa contratual corresponde diretamente ao prêmio bruto ($S_t = "Taxa"_t$), enquanto nos títulos prefixados subtrai-se o CDI anualizado ($S_t = "Taxa"_t - "CDI"_t$). A partir do spread harmonizado, 
calcularam-se a primeira diferença ($Delta S_t = S_t - S_(t-1)$), a taxa ajustada ao prazo ($S_t / ln(max("DU", 2))$) e o Z-Score causal móvel de 60 dias (`Taxa_ZScore`), detalhados na @subcap_implementacao_preprocessor. 
Após a estimação econométrica de cauda (`VaR_99` e `Expected_Shortfall_99`), apurou-se também a variação semanal de cauda (`ES_Lag5_Diff`, definida por $"ES"_t - "ES"_(t-5)$). As variáveis intradiárias (`Spread_Range_Intraday` 
e `Spread_Skew_Intraday`) foram examinadas apenas na etapa exploratória e descartadas antes da clusterização em razão da elevada proporção de valores iguais a zero em pregões com negócio único.

== Tratamento de Discrepâncias e Normalização

Aplicou-se winsorização bilateral nos percentis 1% e 99% sobre todas as variáveis de entrada, entre elas `Volatilidade_EGARCH`, `Expected_Shortfall_99` e `ES_Lag5_Diff`, com limites calibrados no período _In-Sample_ e 
replicados no _Out-of-Sample_ para evitar viés prospectivo (_look-ahead bias_). Para `VaR_99` e `Expected_Shortfall_99`, valores positivos representam perdas (abertura adversa do spread), no mesmo sentido de risco das 
demais variáveis de entrada, e os cálculos em janelas móveis e defasadas foram executados sem preenchimento retroativo com observações futuras. O escalonamento adotou o `RobustScaler` por ativo, 
que subtrai a mediana e divide os valores pelo intervalo interquartil (IQR) #cite(<rousseeuw2011robust>), com limite inferior equivalente a 10% do IQR global do estrato de indexador e truncamento em $[-10, 10]$. Esse mesmo pré-processamento é executado antes da seleção 
de variáveis, da validação do número de grupos e do ajuste do K-Means e do HMM.

== Implementação em Código-Fonte <subcap_implementacao_preprocessor>

As rotinas de tratamento e transformação concentram-se em `preprocessor.py`:

```python
# Harmonização de spread equivalente, prazo e dispersão (preprocessor.py)
spread_pct = ((((1 + cdi / 100.0) ** (1 / 252) - 1) * (taxa / 100.0) + 1) ** 252 - 1) * 100.0 - cdi
df['Spread_Equivalente'] = np.where(is_pct, spread_pct, np.where(is_pure, taxa, taxa - cdi))
df['Taxa_Ajustada_Prazo'] = df['Spread_Equivalente'] / np.log(np.maximum(df['DU_Vencimento'], 2))
df['Taxa_ZScore'] = ((df['Spread_Equivalente'] - roll.mean().values) / roll.std().replace(0, np.nan).values).fillna(0.0)
```
