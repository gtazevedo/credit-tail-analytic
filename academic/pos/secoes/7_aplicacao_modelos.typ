= Aplicação de Modelos <sec_aplicacao_modelos>

Este estudo combina um modelo econométrico de volatilidade condicional com classificadores de aprendizado de máquina para comparar agrupamento estático e dependência temporal em séries de crédito.

== Modelagem Econométrica de Volatilidade (EGARCH-t)

Avaliaram-se 32 especificações da família GARCH #cite(<engle1982autoregressive>)#cite(<bollerslev1986generalized>) com termo autorregressivo AR(1), defasagens ($p, q in \{1, 2\}$), funções de variância (GARCH, EGARCH, GJR, TARCH) e 
inovações Normal e t-Student sobre as 772 debêntures do universo unificado com ao menos 50 observações válidas no período _In-Sample_. A @fig_ranking_garch exibe a posição média das especificações nos critérios AIC e BIC, acompanhada 
da taxa de seleção ótima pelo menor AIC, definida por $W_j = (sum_(i=1)^N I_(i,j) / N) times 100$, em que $I_(i,j) = 1$ quando o modelo $j$ obtém o menor AIC no ativo $i$ ($N=772$). Por legibilidade, exibem-se os 10 modelos mais selecionados (88,0% do total).

#figure(
  [#image("../imagens/comparacao_modelos_ranking_n772_True.png", width: 100%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Ordenação Comparativa dos 10 Principais Modelos GARCH por Menor AIC e BIC no Período de Treino ($N=772$).]
) <fig_ranking_garch>

Embora o modelo AR(1)-EGARCH(2,1,1) t-Student tenha sido selecionado com maior frequência pelo AIC (23,6% dos ativos, com posição média de 8,55 no AIC e 10,19 no BIC e 765 convergências), adotou-se a especificação parcimoniosa AR(1)-EGARCH(1,1,1) #cite(<nelson1991conditional>) 
com inovação t-Student, que alcançou posição média superior em ambos os critérios de informação (7,03 no AIC e 6,25 no BIC, taxa de seleção de 15,9% e 768 convergências em 772 séries). Frente ao GARCH(1,0,1) t-Student 
simétrico (posições médias de 6,98 no AIC e 3,89 no BIC), a formulação exponencial assegura positividade irrestrita da variância condicional e capta a assimetria dos choques de spread, nos quais elevações abruptas de taxa apresentaram 
coeficiente de assimetria positivo ($gamma > 0$) em 55,4% das séries (mediana de $+0,025$). Os parâmetros são estimados exclusivamente no período _In-Sample_ e fixados para a janela _Out-of-Sample_, com atualização recursiva da variância 
condicional restrita às observações passadas:

$ ln(sigma_t^2) = omega + beta ln(sigma_(t-1)^2) + alpha ( abs(z_(t-1)) - E[abs(z_(t-1))] ) + gamma z_(t-1) $

Para assegurar estabilidade numérica em séries de baixa liquidez, fixou-se um limite inferior para os graus de liberdade em $nu = max(2,05; nu_("est"))$, condição necessária para a existência do segundo momento estatístico, e impôs-se um 
limite superior de volatilidade que retém $sigma_("est")(t) = sigma_("est")(t-1)$ por repetição do último valor válido anterior (_forward-fill_) quando a estimativa excede $max(20 times P_(99)(sigma_("IS")); 5,0)$. Nos ativos ilíquidos 
em que o termo autorregressivo AR(1) ou os parâmetros de variância divergem na máxima verossimilhança, o estimador adota especificação de média nula e preserva medidas não negativas de risco na cauda superior. A @fig_diagnostico_residuos 
confirma aprovação de 67,5% no teste de Ljung-Box e 95,5% no ARCH-LM ($alpha = 5\%$, $N=772$). A eliminação da heterocedasticidade condicional em 95,5% das séries sustenta as estimativas de `VaR_99` e `Expected_Shortfall_99`, 
enquanto a autocorrelação residual remanescente decorre da negociação esparsa no mercado secundário.

#figure(
  [#image("../imagens/diagnostico_residuos_egarch.png", width: 72%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Taxa de aprovação dos testes de diagnóstico nos resíduos do EGARCH(1,1,1) t-Student ($N=772$).]
) <fig_diagnostico_residuos>

== Agrupamento Não Supervisionado: K-Means

O K-Means atua como linha de base estática sobre `Taxa_ZScore`, `Expected_Shortfall_99` e `ES_Lag5_Diff` e particiona cada estrato de indexador em $k=3$ regimes pelo algoritmo de Lloyd #cite(<bishop2006pattern>). A escolha de $k=3$ corresponde à escala 
operacional de três níveis de risco e é compatível com o _Elbow Method_ e o índice _Silhouette_ (@fig_cluster_validation). No estrato `IPCA` ($n = 145.734$), o índice _Silhouette_ permanece elevado em $k=3$ ($0,7409$, com inércia de $490.511,87$, 
próximo aos $0,7544$ de $k=2$) antes de reduzir-se a $0,4914$ em $k=4$. Em `CDI_Spread` ($n = 43.353$), $k=3$ atinge o ótimo global ($0,7066$, frente a $0,6401$ em $k=2$ e $0,5726$ em $k=4$). Já em `CDI_Percentual` ($n = 16.776$), a imposição de $k=3$ 
para padronizar os regimes entre indexadores acarreta perda de coesão geométrica ($0,3391$, em comparação a $0,7172$ em $k=2$) e menor separação entre os grupos. O _Label Switching_ foi evitado pela ordenação determinística dos centroides em ordem crescente das variáveis de risco.

#figure(
  [#image("../imagens/cluster_val_elbow_silhouette.png", width: 100%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Elbow Method (Inércia Intra-Cluster) e Silhouette Score Médio por Número de Clusters ($k$) (IPCA).]
) <fig_cluster_validation>

== Modelos Ocultos de Markov (HMM)

O modelo Gaussian HMM #cite(<rabiner1989tutorial>) incorpora a dependência temporal por meio de uma cadeia de Markov oculta de três estados ($P(S_t = j | S_(t-1) = i) = A_(i j)$), com parâmetros estimados pelo algoritmo de Baum-Welch #cite(<baum1970maximization>). 
Para evitar estados absorventes, aplicou-se regularização de Laplace com limite inferior de 1%:

$ P'_(i j) = (C_(i j) + 1) / ( sum_(k=1)^3 C_(i k) + 3 ), quad P_(i j) = max(P'_(i j); 0,01) / (sum_(k=1)^3 max(P'_(i k); 0,01)) $

Para evitar vazamento de informação futura (_look-ahead bias_) por suavização retroativa (_smoothing_), a inferência em cada pregão $t$ utiliza apenas o histórico observado até aquele instante ($X_(1:t)$). As probabilidades filtradas de crise (`Prob_Crise_HMM`) 
são calculadas de forma estritamente causal pelo algoritmo _Forward_, $P(S_t | X_(1:t))$, enquanto o estado discreto do ativo em $t$ decorre da decodificação de Viterbi em janela expansiva truncada em $t$.

== Modelo Ensemble <subcap_modelo_ensemble>

Com base na combinação linear de classificadores #cite(<kittler1998combining>), o modelo Ensemble integra o escore contínuo de crise do K-Means à probabilidade filtrada do HMM. A ponderação foi calibrada por _Grid Search_ no _In-Sample_ sobre 11 pares complementares 
(% HMM / % K-Means, de 0/100 a 100/0, em passos de 10 p.p.), simulados sob a regra Vende Amarelo para maximizar o _Calmar Ratio_ (@fig_ensemble_sensitivity), métrica adotada pela indexação das debêntures ao CDI e baixa dispersão diária de preços.

#figure(
  [#image("../imagens/sensitivity_ensemble_amarelo.png", width: 88%)
    #v(2pt)
    #text(size: 10pt)[Fonte: Elaborado pelo autor (2026).]],
  caption: [Análise de Sensibilidade das ponderações do Ensemble (% HMM / % K-Means) sob a regra Vende Amarelo no período In-Sample.]
) <fig_ensemble_sensitivity>

A busca no período _In-Sample_ selecionou a combinação 30/70 (30% HMM e 70% K-Means), com _Calmar Ratio_ de 1,268, taxa composta de crescimento anual (CAGR) de 5,45% e _drawdown_ máximo de $-4,30\%$ (ante 0,479 em 0/100 e 1,122 em 100/0). 
Contudo, o _Calmar Ratio_ cai para 1,048 em 20/80 e para 0,988 em 40/60. Essa variação indica sensibilidade local à janela de treino e risco de sobreajuste (_overfitting_), pois o máximo em 30/70 ocorre em um pico estreito e não em um platô estável. Como a métrica 
divide o retorno pelo _drawdown_ máximo, pequenas mudanças na ordem de saída ou recompra de poucos títulos em eventos de cauda alteram o denominador de forma descontínua. Isso explica a mudança de $-8,62\%$ (0/100) para $-4,30\%$ (30/70) e a volta para $-4,81\%$ (40/60). 
O escore combinado aplica média móvel exponencial causal de 21 dias úteis na escala de 0 a 100, $"Score"_t = "EMA"_(21)[100 times (0,30 times "Prob_Crise_HMM"_t + 0,70 times "Prob_Crise_KMeans"_t)]$, em que $"Prob_Crise_KMeans"_t = 1 - d_("Vermelho") / sum_k d_k$ mede a 
proximidade normalizada ao centroide Vermelho, com limiares em 35 (Amarelo) e 60 (Vermelho).

== Protocolos de Validação Operacional <subcap_kupiec_backtest>

O protocolo no período _Out-of-Sample_ compreendeu duas fases. Inicialmente, realizou-se a validação estatística de cobertura incondicional de #cite(<kupiec1995techniques>, form: "prose") 
e condicional de #cite(<christoffersen1998>, form: "prose") para o VaR a 99%. Em seguida, executou-se a simulação financeira (_backtest_) frente ao _Buy-and-Hold_ em retornos totais nominais 
(variação do preço unitário somada a juros e amortizações), líquidos do custo de transação de 50 bps por ordem. No pregão inicial, o capital é dividido em pesos iguais entre os títulos vigentes negociados na data. 
Sinais de transição de regime identificados no fechamento do pregão $t$ são executados somente no fechamento do pregão seguinte ($t+1$). Na venda, a posição é liquidada integralmente e inicia quarentena de 180 dias úteis, enquanto o caixa 
ocioso rende 100% do CDI diário e é reaplicado em pesos iguais nos títulos vigentes que permaneçam no regime Verde por 15 pregões consecutivos e cujo spread cubra o custo transacional em até 3 meses.

== Implementação em Código-Fonte

As rotinas de modelagem e restrições analíticas encontram-se em `volatility.py` e `regime.py`:

```python
# Limite inferior dos graus de liberdade, VaR/ES analíticos e limite superior de volatilidade (volatility.py)
nu = res_is.params.get('nu', 5.0)
nu_es = max(nu, 2.05)
q_t = stats.t.ppf(1 - alpha, df=nu)
es_pad = (stats.t.pdf(q_t, df=nu) / alpha * (nu + q_t**2) / (nu - 1)) / np.sqrt(nu_es / (nu_es - 2))
var_99, es_99 = cond_mean + cond_vol * model.distribution.ppf(1 - alpha, nu), cond_mean + cond_vol * es_pad
vol = cond_vol / 100.0; cond_vol = cond_vol.mask(vol > max(np.nanpercentile(vol.iloc[:split_idx], 99) * 20.0, 5.0)).ffill()

# Gaussian HMM com suavização de Laplace e limite mínimo de transição (regime.py)
A = (trans_counts + 1.0) / (trans_counts + 1.0).sum(axis=1, keepdims=True)
hmm.transmat_ = np.maximum(A, 0.01) / np.maximum(A, 0.01).sum(axis=1, keepdims=True)
```
