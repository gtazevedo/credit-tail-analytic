= Conclusão <sec_conclusao>

Este trabalho desenvolveu e avaliou uma metodologia causal de monitoramento de risco de crédito para debêntures brasileiras que combina volatilidade condicional e classificação não supervisionada de 
regimes latentes. Sobre um universo unificado de 923 debêntures (455.460 observações), o modelo AR(1)-EGARCH(1,1,1) $t$-Student foi selecionado e diagnosticado em 772 séries elegíveis no período 
_In-Sample_ (2018 a 2022), validado em cauda sobre 663 séries e simulado em carteira sobre os 711 títulos desse universo negociados no _Out-of-Sample_ (2023 a 2026).

Na etapa econométrica, `Delta_Spread` alcançou estacionariedade em 95,2% das séries (846 de 889) no teste ADF, e os resíduos do EGARCH(1,1,1) $t$-Student obtiveram aprovação de 95,5% no ARCH-LM e 
67,5% no Ljung-Box. Após a exclusão _ex-ante_ de atributos intradiários com excesso de valores iguais a zero, a restrição $|r| < 0,70$ e a winsorização calibrada no treino, o trio `Taxa_ZScore`, 
`Expected_Shortfall_99` e `ES_Lag5_Diff` obteve o segundo lugar na Contagem de Borda (73 pontos) e foi adotado pelo menor Índice Davies-Bouldin (0,5180) e pela coerência teórica do _Expected Shortfall_. 
Na validação do `VaR_99`, a baixa liquidez limitou a aprovação em Kupiec a 44,6% (26,5% em CDI Spread), mas o teste de Christoffersen manteve não rejeição de 90,2% (100,0% em CDI Percentual e 91,5% em IPCA), 
compatível com a ausência de agrupamento temporal de violações.

Na quarentena de 180 dias úteis (sinal Vermelho), o Gaussian HMM causal antecipou todos os nove eventos (Unigel 180 du, Pão de Açúcar 180 du e Casas Bahia 173 du), ante oito de nove no K-Means. No _backtest_ 
com liquidação em $t+1$ e custo de 50 bps, todas as regras superaram o _Buy-and-Hold_ (22,34%), mas permaneceram abaixo do CDI acumulado (53,32%). O HMM (Vende Amarelo) obteve 35,61% (Calmar de 1,718, _turnover_ de 79,64% a.a., $p = 0,0475$), enquanto o Ensemble (Vende Vermelho, 30% HMM e 70% K-Means) alcançou o maior Calmar (1,783), menor _drawdown_ ($-4,27\%$) e retorno de 29,10% com o menor _turnover_ ativo (21,54% a.a., $p = 0,0310$); com o sinal Amarelo, o Ensemble registrou 25,49% e _turnover_ de 80,53% a.a. ($p = 0,2200$).

Como limitação operacional, o uso exclusivo de negócios do REUNE evita marcações artificiais, mas impede atualizações diárias em intervalos prolongados sem transações, como nos 90 du prévios ao 
Grupo Casas Bahia, além de exigir limites numéricos ($nu >= 2,05$ e limite superior $max(20 times P_(99)(sigma_("IS")); 5,0)$) na estimação por máxima verossimilhança. Extensões futuras incluem redes recorrentes 
de tempo contínuo (_Continuous-Time_ RNNs) para espaçamentos irregulares entre negócios, variáveis macroeconômicas na matriz de transição do HMM e estimação conjunta por modelos _Markov-Switching_
 GARCH (MS-GARCH) via MCMC.
