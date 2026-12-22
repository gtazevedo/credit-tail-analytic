= Conclusão <sec_conclusao>

Este trabalho desenvolveu e avaliou uma metodologia causal de monitoramento de risco de crédito para debêntures brasileiras que combina volatilidade condicional e classificação não supervisionada de 
regimes latentes. Sobre um universo unificado de 923 debêntures (455.460 observações), o modelo AR(1)-EGARCH(1,1,1) $t$-Student foi selecionado e diagnosticado em 772 séries elegíveis no período 
_In-Sample_ (2018 a 2022), validado em cauda sobre 663 séries e simulado em carteira sobre 711 títulos no _Out-of-Sample_ (2023 a 2026).

Na etapa econométrica, `Delta_Spread` atingiu estacionariedade em 95,2% das séries (846 de 889), e o EGARCH(1,1,1) $t$-Student obteve 95,5% de aprovação no ARCH-LM e 67,5% no Ljung-Box. Após a 
exclusão _ex-ante_ de atributos intradiários com excesso de zeros, a restrição $|r| < 0,70$ e a winsorização no treino, selecionou-se o trio `Taxa_ZScore`, `Expected_Shortfall_99` e `ES_Lag5_Diff` 
pelo menor Índice Davies-Bouldin (0,5180) e pela coerência do _Expected Shortfall_. Na validação do `VaR_99`, os parâmetros fixos do EGARCH-t subestimaram violações extremas em Kupiec (44,6%), 
limitação econométrica central, embora Christoffersen tenha mantido 90,2% de independência.

Na quarentena de 180 du, o Gaussian HMM antecipou todos os nove eventos corporativos, ante oito no K-Means. No _backtest_ ($t+1$, 50 bps), todas as regras superaram o _Buy-and-Hold_ (22,34%), 
com maior retorno acumulado no HMM Vende Amarelo (35,61%; $p < 0,05$) e maior _Calmar Ratio_ no Ensemble base (1,783; $p < 0,05$), enquanto o Ensemble Vende Amarelo recuou para 25,49% por sobreajuste 
tático. Nenhuma estratégia superou o CDI (53,32%); o uso restringe-se à mitigação relativa de perdas em mandatos de crédito privado.

Como limitação operacional, o uso exclusivo de negócios do REUNE evita marcações artificiais, mas impede atualizações diárias em intervalos sem transações (90 du prévios ao Grupo Casas Bahia) 
e exige limites numéricos ($nu >= 2,05$ e $max(20 times P_(99)(sigma_("IS")); 5,0)$) na máxima verossimilhança. Extensões futuras incluem redes recorrentes de tempo contínuo (_Continuous-Time_ RNNs) 
para espaçamentos irregulares, variáveis macroeconômicas na matriz do HMM e estimação via _Markov-Switching_ GARCH (MS-GARCH) #cite(<ardia2019markov>) por MCMC.
