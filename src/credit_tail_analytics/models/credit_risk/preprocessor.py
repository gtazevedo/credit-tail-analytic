import numpy as np
import pandas as pd
import logging
from typing import Dict
from credit_tail_analytics.utils import dados_dir

logger = logging.getLogger(__name__)

INDEXADOR_GRUPO_MAP = {
    'DI_SPREAD':      'CDI_Spread',
    'DI_PERCENTUAL':  'CDI_Percentual',
    'IPCA':           'IPCA',
    'IGPM':           'IGPM',
    'PRE':            'PRE',
}

INDEXADOR_OUTRO = 'Outro'


class DataPreprocessor:
    def __init__(
        self,
        filter_low_liquidity: bool = True,
        split_date: str = '2023-01-01',
    ) -> None:
        self.filter_low_liquidity = filter_low_liquidity
        self.split_date = pd.to_datetime(split_date)
        
        # volume_map: Score_Liquidez mais alto = mais líquido
        self.volume_map: Dict[str, int] = {
            'Até 1MM':         1,   # Faixa 3 ANBIMA — excluída quando filter_low_liquidity=True
            'Entre 1MM e 5MM': 2,
            'Superior a 5MM':  3,
        }

    def process(self, df: pd.DataFrame) -> pd.DataFrame:
        # Filtro hardcoded para ativos com erros crônicos de marcação que distorcem o motor
        if 'Ticker' in df.columns:
            df = df[df['Ticker'] != 'RDVT11'].copy()
            
        df = self._validate_input(df)
        df = self._feature_engineering(df)
        return df

    def _validate_input(self, df: pd.DataFrame) -> pd.DataFrame:
        df = df.copy()
        required_columns = [
            'Data', 'Ticker', 'Indexador', 'PU',
            'Faixa_Volume_ANBIMA', 'Taxa_Ativo', 'DU_Vencimento',
            'Taxa_Minima', 'Taxa_Maxima'
        ]
        missing = [col for col in required_columns if col not in df.columns]
        if missing:
            raise ValueError(f"Colunas obrigatórias ausentes: {missing}")

        df['Data'] = pd.to_datetime(df['Data'])
        df.sort_values(by=['Ticker', 'Data'], inplace=True)
        df.reset_index(drop=True, inplace=True)
        return df

    def _feature_engineering(self, df: pd.DataFrame) -> pd.DataFrame:
        # 1. Score de liquidez
        df['Score_Liquidez'] = (
            df['Faixa_Volume_ANBIMA'].map(self.volume_map).fillna(1).astype(int)
        )

        # 2. Log-retorno do PU
        df['Log_Retorno'] = np.log(df['PU'] / df.groupby('Ticker')['PU'].shift(1))

        # 3. Reclassificação do Indexador (separa DI% do DI+)
        # Usamos apenas dados In-Sample para evitar data leakage
        mask_is = df['Data'] < self.split_date
        medias_taxa_is = df[mask_is].groupby('Ticker')['Taxa_Ativo'].mean()
        primeira_taxa = df.groupby('Ticker')['Taxa_Ativo'].transform('first')
        
        # Mapeia as médias IS e, para ativos exclusivamente OOS, usa apenas a primeira cotação observada (causal)
        medias_taxa = df['Ticker'].map(medias_taxa_is).fillna(primeira_taxa)

        is_di = df['Indexador'].str.upper() == 'DI'
        is_percent = medias_taxa > 30
        df.loc[is_di & is_percent,  'Indexador'] = 'DI_Percentual'
        df.loc[is_di & ~is_percent, 'Indexador'] = 'DI_Spread'

        # 4. Dados macroeconômicos (CDI, IPCA, IGPM)
        logger.info("Carregando dados macroeconômicos (dados/macro_data.csv)...")
        try:
            macro_path = str(dados_dir() / 'macro_data.csv')
            df_macro = pd.read_csv(macro_path)
            df_macro['Data'] = pd.to_datetime(df_macro['Data'])
            df = pd.merge(df, df_macro, on='Data', how='left')
            df['CDI_Anual']    = df['CDI_Anual'].ffill()
            df['IPCA_Mensal']  = df['IPCA_Mensal'].ffill()
            df['IGPM_Mensal']  = df['IGPM_Mensal'].ffill()
        except Exception as e:
            logger.warning(f"Falha ao carregar dados macroeconômicos. Erro: {e}")
            df['CDI_Anual']   = 10.4
            df['IPCA_Mensal'] = 0.5
            df['IGPM_Mensal'] = 0.5

        # 5b. Grupo canônico por indexador
        df['Indexador_Grupo'] = (
            df['Indexador']
            .str.upper()
            .str.strip()
            .map(lambda x: INDEXADOR_GRUPO_MAP.get(x, INDEXADOR_OUTRO))
        )

        # 6. Spread equivalente (normalizado por indexador) — vetorizado
        idx_upper = df['Indexador'].str.upper()
        taxa      = df['Taxa_Ativo']
        cdi       = df['CDI_Anual']

        # DI_PERCENTUAL: converte via fator diário e extrai prêmio sobre o CDI
        is_pct            = idx_upper == 'DI_PERCENTUAL'
        fator_diario_cdi  = (1 + cdi / 100.0) ** (1 / 252)
        fator_diario_tit  = (fator_diario_cdi - 1) * (taxa / 100.0) + 1
        spread_pct        = (fator_diario_tit ** 252 - 1) * 100.0 - cdi

        # DI_SPREAD / IPCA / IGPM / IGPM: taxa já é spread puro
        is_pure = idx_upper.isin(['DI_SPREAD', 'IPCA', 'IGPM'])

        # Demais (PRE, Outro…): taxa − CDI
        spread_outros = taxa - cdi

        df['Spread_Equivalente'] = np.where(
            is_pct,  spread_pct,
            np.where(is_pure, taxa, spread_outros)
        )

        # 7. Taxa ajustada pelo prazo
        du_seguro = np.maximum(df['DU_Vencimento'], 2)
        df['Taxa_Ajustada_Prazo'] = df['Spread_Equivalente'] / np.log(du_seguro)

        # 8. Spread com forward-fill + Z-Score rolante (janela 60 dias)
        df['Spread_Ffill'] = df.groupby('Ticker')['Spread_Equivalente'].ffill()

        def calc_zscore(x):
            r = x.rolling(window=60, min_periods=10)
            return (x - r.mean()) / r.std().replace(0, np.nan)

        df['Taxa_ZScore'] = (
            df.groupby('Ticker')['Spread_Ffill']
            .transform(calc_zscore)
            .fillna(0)
        )

        # 9. Delta_Spread — input do EGARCH
        df['Delta_Spread'] = df.groupby('Ticker')['Spread_Equivalente'].diff()

        # 9.5 Features Preditivas Intraday (Microestrutura)
        # Preenche NaNs com a própria taxa (se não houve range negociado no dia)
        df['Taxa_Minima'] = df['Taxa_Minima'].fillna(df['Taxa_Ativo'])
        df['Taxa_Maxima'] = df['Taxa_Maxima'].fillna(df['Taxa_Ativo'])
        
        # Range = Máximo - Mínimo do dia. Explode quando formadores de mercado estão ansiosos (Bid-Ask alargado)
        df['Spread_Range_Intraday'] = df['Taxa_Maxima'] - df['Taxa_Minima']
        
        # Skew = (Fechamento - Mínimo) / (Range). Varia de 0 (fechou na mínima) a 1 (fechou na máxima).
        # Sinaliza pressão compradora ou vendedora no dia.
        df['Spread_Skew_Intraday'] = (df['Taxa_Ativo'] - df['Taxa_Minima']) / (df['Spread_Range_Intraday'] + 1e-6)

        # 10. Filtro de liquidez: Banimento Transversal de Tickers Cronicamente Ilíquidos
        if self.filter_low_liquidity:
            split_dt = pd.to_datetime(self.split_date)
            df_is = df[df['Data'] < split_dt]
            
            if not df_is.empty:
                # Calcula a % de dias que cada Ticker passou na Faixa 3 durante o In-Sample
                mask_baixa_is = df_is['Score_Liquidez'] == 1
                taxa_iliquidez = mask_baixa_is.groupby(df_is['Ticker']).mean()
                
                # Bane tickers que ficaram >= 95% do In-Sample como Faixa 3 (Massa Falida / Cronicamente Ilíquido)
                tickers_banidos = taxa_iliquidez[taxa_iliquidez >= 0.95].index.tolist()
                
                if tickers_banidos:
                    n_banidos = len(tickers_banidos)
                    linhas_antes = len(df)
                    df = df[~df['Ticker'].isin(tickers_banidos)].reset_index(drop=True)
                    linhas_depois = len(df)
                    logger.info(
                        f"Filtro de liquidez (Ticker Ban): {n_banidos} ativos banidos por "
                        f"serem cronicamente ilíquidos no In-Sample. "
                        f"({linhas_antes - linhas_depois} observações deletadas no total)."
                    )
            else:
                logger.warning("Filtro de liquidez ativo, mas não há dados In-Sample para calibrar o banimento.")

        return df
