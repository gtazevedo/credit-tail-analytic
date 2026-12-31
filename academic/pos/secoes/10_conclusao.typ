= Conclusão <sec_conclusao>

Este trabalho avaliou uma metodologia causal de risco de crédito para debêntures brasileiras que combina volatilidade condicional e classificação não supervisionada de regimes latentes. Sobre 
923 debêntures (455.460 observações), o AR(1)-EGARCH(1,1,1) t-Student foi selecionado em 772 séries _In-Sample_ (2018–2022), validado em 663 séries e simulado em 711 títulos _Out-of-Sample_ (2023–2026).

Na etapa econométrica, `Delta_Spread` atingiu estacionariedade em 95,2% das séries (846 de 889), e o EGARCH(1,1,1) t-Student obteve 95,5% de aprovação no ARCH-LM e 67,5% no Ljung-Box. Após a 
exclusão _ex-ante_ de atributos intradiários com excesso de zeros, a restrição $|r| < 0,70$ e a winsorização no treino, selecionou-se o trio `Taxa_ZScore`, `Expected_Shortfall_99` e `ES_Lag5_Diff` 
pelo menor Índice Davies-Bouldin (0,5180) e pela coerência do _Expected Shortfall_. Na validação do `VaR_99`, os parâmetros fixos do EGARCH-t subestimaram violações extremas em Kupiec (44,6%), 
limitação econométrica central, embora Christoffersen tenha mantido 90,2% de independência.

Ao incorporar dependência temporal, o Gaussian HMM antecipou todos os nove eventos na quarentena de 180 du (contra oito no K-Means) e obteve o maior retorno no _backtest_ ($t+1$, 50 bps) na regra Vende Amarelo (35,61%, $p < 0,05$), 
mas com volatilidade de 9,07% e giro de 79,64% a.a. Já o Ensemble (Vende Vermelho) obteve o melhor equilíbrio risco-retorno, 
com Calmar de 1,783 ($p < 0,05$), retorno de 29,10%, _drawdown_ de $-4,27\%$ e _turnover_ de 21,54% a.a., enquanto o Ensemble (Vende Amarelo) caiu para 25,49%, resultado compatível com a sensibilidade dos 
pesos à janela de treino e o giro elevado (80,53% a.a.). Todas as regras superaram o _Buy-and-Hold_ (22,34%), mas ficaram abaixo do CDI (53,32%), com ganho restrito à proteção relativa em crédito privado.

Como limitação operacional, o uso exclusivo de negócios do REUNE evita marcações artificiais, mas impede atualizações diárias em intervalos sem transações (90 du prévios ao Grupo Casas Bahia) 
e exige limites numéricos ($nu >= 2,05$ e $max(20 times P_(99)(sigma_("IS")); 5,0)$) na máxima verossimilhança. Extensões futuras incluem redes recorrentes contínuas (_Continuous-Time_ RNNs) para espaçamentos 
irregulares, variáveis macroeconômicas na matriz do HMM, estimação via _Markov-Switching_ GARCH (MS-GARCH) #cite(<ardia2019markov>) por MCMC e validação em janelas móveis (_walk-forward_) para testar os pesos 
do Ensemble frente a alocações fixas (0/100, 50/50 e 100/0).
