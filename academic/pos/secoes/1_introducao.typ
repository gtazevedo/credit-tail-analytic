= Introdução <sec_introducao>

A Estatística aplicada à Ciência de Dados estabelece métodos analíticos para estimar eventos sob incerteza quantitativa. No mercado de capitais, formulações 
baseadas em dados produzem estimativas probabilísticas para a precificação de ativos e a gestão de risco #cite(<hull2012risk>).

Nas séries temporais financeiras, a econometria tradicional concentra-se na heterocedasticidade condicional por formulações de parâmetros fixos, ao passo que modelos de aprendizado profundo demandam 
históricos contínuos e volumosos. No mercado secundário brasileiro, contudo, a baixa liquidez impede a observação contínua de cotações, o que inviabiliza redes neurais densas.

Nesse cenário de negociações esparsas, a integração entre modelos econométricos (EGARCH-t) e aprendizado de máquina não supervisionado (K-Means e Modelos Ocultos de Markov) 
permite identificar regimes latentes com menor número de parâmetros e maior estabilidade de estimação.

O objetivo deste estudo é empregar essa integração metodológica para gerar sinais preventivos sobre a transição de títulos de crédito corporativo para estados de estresse, com foco
nas debêntures, que apresentaram uma expansão de 307% entre 2020 e 2025 e consolidaram-se na captação corporativa #cite(<anbima2026recorde>). Apesar desse crescimento, o mercado 
apresenta baixa liquidez. Conforme sintetizado por Sheng e Saito (#cite(<sheng2008liquidez>, form: "year")), o segmento apresenta as seguintes características estruturais:

- Transações dispersas entre a Bolsa de Valores de São Paulo (Bovespa Fix) e o Sistema Nacional de Debêntures (SND);
- Baixa atividade e reduzido número de negócios diários, com longos períodos sem transações e baixo volume financeiro em diversas emissões;
- Predominância de debêntures de médio prazo (vencimento em torno de quatro anos);
- Demanda significativa por investidores institucionais e fundos de pensão;
- Em geral as emissões não são conversíveis em ações;
- Alguns investidores adquirem debêntures e as mantêm até o vencimento.

Essas características persistem nos dados observados, com volumes concentrados abaixo de R\$ 1 milhão e retenção até o vencimento #cite(<barra2021estudo>)#cite(<anbima2026recorde>). Em contrapartida, 
os prazos alongaram-se, com mediana de 6,0 anos na emissão e de 5,12 anos de prazo residual nas negociações secundárias. Nesse contexto de prazos longos e baixa liquidez, a identificação 
de regimes latentes permite detectar aumentos de risco antes de quedas relevantes de preço.