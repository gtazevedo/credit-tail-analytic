import numpy as np
import pandas as pd
import scipy.stats as stats
from arch import arch_model
from typing import Tuple, Union
import logging
from credit_tail_analytics.utils import dados_dir
from tqdm import tqdm

logger = logging.getLogger(__name__)

class VolatilityEstimator:
    def __init__(self, save_egarch: bool = False, use_cache: bool = False):
        self.save_egarch = save_egarch
        self.use_cache = use_cache
        self._volatility_built: bool = False

    def _egarch_var(
        self,
        group_df: pd.DataFrame,
        split_date: str,
        alpha: float = 0.01,
    ) -> Tuple[pd.Series, pd.Series, pd.Series]:
        returns = group_df['Delta_Spread']
        datas   = group_df['Data']

        vol_series = pd.Series(np.nan, index=returns.index)
        var_series = pd.Series(np.nan, index=returns.index)
        es_series  = pd.Series(np.nan, index=returns.index)

        valid_idx = returns.dropna().index
        if len(valid_idx) < 30:
            return vol_series, var_series, es_series

        returns_scaled = returns.loc[valid_idx] * 100
        datas_valid    = datas.loc[valid_idx]

        split_dt  = pd.to_datetime(split_date)
        train_mask = datas_valid < split_dt
        split_idx  = train_mask.sum()

        if split_idx < 25:
            return vol_series, var_series, es_series

        try:
            ticker_str = group_df['Ticker'].iloc[0] if 'Ticker' in group_df.columns else 'UNKNOWN'
            cache_path = dados_dir() / 'egarch' / f"{ticker_str}_series.csv"
            
            if self.use_cache and cache_path.exists():
                df_cache = pd.read_csv(cache_path)
                cond_vol = pd.Series(df_cache['Cond_Vol'].values, index=valid_idx)
                var_99   = pd.Series(df_cache['VaR_99'].values, index=valid_idx)
                cond_es  = pd.Series(df_cache['ES_99'].values, index=valid_idx)
                
                vol_series.loc[valid_idx] = cond_vol / 100
                var_series.loc[valid_idx] = var_99  / 100
                es_series.loc[valid_idx]  = cond_es / 100
            else:
                model = arch_model(
                    returns_scaled,
                    mean='AR', lags=1,
                    vol='EGARCH', p=1, o=1, q=1,
                    dist='t',
                    rescale=False,
                )
                res_is  = model.fit(last_obs=split_idx, disp='off', show_warning=False)

                # Guarda de estabilidade numérica: se AR(1) ou variância divergirem em série ilíquida,
                # recua para especificação de média nula (mean='Zero').
                ar_phi = abs(float(res_is.params.get('Delta_Spread[1]', 0.0)))
                alpha_1 = abs(float(res_is.params.get('alpha[1]', 0.0)))
                gamma_1 = abs(float(res_is.params.get('gamma[1]', 0.0)))
                if ar_phi >= 0.99 or alpha_1 > 50.0 or gamma_1 > 50.0 or not np.isfinite(res_is.loglikelihood):
                    logger.debug(f"[{ticker_str}] Convergência AR(1) instável (phi={ar_phi:.2f}, alpha={alpha_1:.2f}); usando mean='Zero'.")
                    model = arch_model(
                        returns_scaled,
                        mean='Zero',
                        vol='EGARCH', p=1, o=1, q=1,
                        dist='t',
                        rescale=False,
                    )
                    res_is = model.fit(last_obs=split_idx, disp='off', show_warning=False)

                res_oos = model.fix(res_is.params)

                cond_vol  = res_oos.conditional_volatility
                cond_mean = returns_scaled - res_oos.resid

                nu      = res_is.params.get('nu', 5.0)
                q_alpha = model.distribution.ppf(1 - alpha, nu)
                var_99  = cond_mean + cond_vol * q_alpha

                q_t = stats.t.ppf(1 - alpha, df=nu)
                es_t = stats.t.pdf(q_t, df=nu) / alpha * (nu + q_t**2) / (nu - 1) if nu > 1.01 else 0.0
                
                # Se nu <= 2, a variância teórica é infinita, e o ES diverge. 
                # Para manter o sinal qualitativo (cauda pesadíssima) sem destruir o array com NaNs,
                # ancoramos 'nu' marginalmente acima de 2 (2.05) para o cálculo do multiplicador de escala.
                nu_es = max(nu, 2.05)
                scale = np.sqrt(nu_es / (nu_es - 2))
                es_t_padronizado = es_t / scale if nu > 1.01 else 5.0 # fallback multiplier for extreme tails
                
                cond_es = cond_mean + cond_vol * es_t_padronizado

                if self.save_egarch:
                    try:
                        out_dir = dados_dir() / 'egarch'
                        out_dir.mkdir(parents=True, exist_ok=True)
                        
                        with open(out_dir / f"{ticker_str}_params.txt", 'w') as f:
                            f.write(res_is.summary().as_text())
                        
                        df_series = pd.DataFrame({
                            'Data': datas_valid,
                            'Returns_Scaled': returns_scaled,
                            'Cond_Vol': cond_vol,
                            'Cond_Mean': cond_mean,
                            'VaR_99': var_99,
                            'ES_99': cond_es
                        })
                        df_series.to_csv(out_dir / f"{ticker_str}_series.csv", index=False)
                    except Exception as e:
                        logger.debug(f"Falha ao salvar egarch para {ticker_str}: {e}")

                vol_series.loc[valid_idx] = cond_vol / 100
                var_series.loc[valid_idx] = var_99  / 100
                es_series.loc[valid_idx]  = cond_es / 100

            # ------------------------------------------------------------------
            # Filtro de sanidade pós-EGARCH
            # O otimizador SLSQP pode convergir para soluções degeneradas quando
            # há saltos extremos de spread (ex: recuperação judicial de um emissor),
            # produzindo vol condicional na casa de milhares e VaR de milhões.
            # Nesses casos nulificamos as estimativas afetadas (→ NaN) para que
            # o ativo seja excluído das métricas de risco mas não do universo.
            # Limites calculados sobre o período IS (sem look-ahead bias).
            # ------------------------------------------------------------------
            try:
                ticker_str = group_df['Ticker'].iloc[0] if 'Ticker' in group_df.columns else '?'
                is_mask    = datas_valid < split_dt

                # P99 da volatilidade IS — teto de referência
                vol_is_p99 = np.nanpercentile((cond_vol / 100).loc[is_mask], 99) if is_mask.any() else np.inf
                # Limiar: 20x o P99 IS. Mitiga falhas de convergência do algoritmo SLSQP
                # sob saltos discretos na microestrutura de ativos ilíquidos.
                vol_teto = max(vol_is_p99 * 20.0, 5.0)  # piso de 5% a.a.

                # Máscara de observações inválidas
                # Filtro de sanidade: Restrição imposta a variâncias divergentes.
                # VaR negativo ocorre quando o carrego (drift) supera o risco em ativos de ultra baixa volatilidade.
                invalid_mask = (cond_vol / 100) > vol_teto

                n_invalid = invalid_mask.sum()
                if n_invalid > 0:
                    logger.warning(
                        f"[EGARCH Sanidade] {ticker_str}: {n_invalid} obs inválidas "
                        f"(Vol>{vol_teto:.2f}) → imputadas (ffill). "
                        f"Vol max raw: {(cond_vol/100).max():.2f}"
                    )
                    vol_series.loc[invalid_mask.index[invalid_mask]] = np.nan
                    var_series.loc[invalid_mask.index[invalid_mask]] = np.nan
                    es_series.loc[invalid_mask.index[invalid_mask]]  = np.nan

            except Exception as e_sanity:
                logger.debug(f"[EGARCH Sanidade] Falha no filtro: {e_sanity}")
            
            # Preenche os NaNs (causados por invalid_mask ou gaps numéricos) apenas para frente (estritamente causal)
            vol_series = vol_series.ffill()
            var_series = var_series.ffill()
            es_series  = es_series.ffill()

        except Exception as e:
            logger.debug(f"Falha EGARCH: {e}")
            return vol_series, np.maximum(var_series, 0.0), np.maximum(es_series, 0.0)

        # Convenção de risco de spread: abertura adversa (cauda superior, valores >= 0)
        var_series = np.maximum(var_series, 0.0)
        es_series  = np.maximum(es_series, 0.0)

        return vol_series, var_series, es_series

    @staticmethod
    def _kupiec_pof_test(
        retornos: Union[pd.Series, np.ndarray],
        var_limits: Union[pd.Series, np.ndarray],
        nivel_confianca: float = 0.99,
    ) -> float:
        ret = np.asarray(retornos)
        var = np.asarray(var_limits)
        mask = ~np.isnan(ret) & ~np.isnan(var)
        ret, var = ret[mask], var[mask]
        n = len(ret)
        if n == 0:
            return np.nan

        failures   = np.sum(ret > var)
        p_expected = 1.0 - nivel_confianca

        if failures == 0:
            lr_stat = -2 * n * np.log(1 - p_expected)
        else:
            failure_rate = failures / n
            if failure_rate >= 1.0:
                lr_stat = -2 * n * np.log(p_expected)
            else:
                num = ((1 - p_expected) ** (n - failures)) * (p_expected ** failures)
                den = ((1 - failure_rate) ** (n - failures)) * (failure_rate ** failures)
                if den <= 0 or num <= 0:
                    return np.nan
                lr_stat = -2 * np.log(num / den)

        return 1.0 - stats.chi2.cdf(lr_stat, df=1)

    def build_volatility_features(self, df: pd.DataFrame, split_date: str) -> pd.DataFrame:
        """Estima EGARCH para cada Ticker e preenche Volatilidade_EGARCH, VaR_99 e Expected_Shortfall_99."""
        if self._volatility_built:
            logger.info("build_volatility_features() já foi executado — pulando (evita duplo EGARCH).")
            return df

        if not self.use_cache and self.save_egarch:
            cache_dir = dados_dir() / 'egarch'
            if cache_dir.exists():
                removed = 0
                for f in cache_dir.glob('*_series.csv'):
                    f.unlink(missing_ok=True)
                    removed += 1
                for f in cache_dir.glob('*_params.txt'):
                    f.unlink(missing_ok=True)
                    removed += 1
                if removed > 0:
                    logger.info(f"Cache EGARCH limpo antes do recálculo: {removed} arquivos removidos de {cache_dir}.")
            
        df = df.copy()
        df['Volatilidade_EGARCH'] = np.nan
        df['VaR_99'] = np.nan
        df['Expected_Shortfall_99'] = np.nan

        def run_egarch(group):
            vol, var, es = self._egarch_var(group, split_date)
            return pd.DataFrame({'Volatilidade_EGARCH': vol, 'VaR_99': var, 'Expected_Shortfall_99': es})
        
        tqdm.pandas(desc="Calculando EGARCH por Ticker")
        egarch_res = df.groupby('Ticker').progress_apply(run_egarch)
        
        if isinstance(egarch_res.index, pd.MultiIndex):
            egarch_res = egarch_res.reset_index(level=0, drop=True)
            
        df.drop(columns=['Volatilidade_EGARCH', 'VaR_99', 'Expected_Shortfall_99'], inplace=True)
        df = df.join(egarch_res)

        # Features causais derivadas pós-EGARCH (agrupadas por Ticker, sem look-ahead bias)
        df.sort_values(['Ticker', 'Data'], inplace=True)
        df.reset_index(drop=True, inplace=True)
        g = df.groupby('Ticker')
        df['Delta_ES_99'] = g['Expected_Shortfall_99'].diff().fillna(0.0)
        df['ES_Lag5_Diff'] = (df['Expected_Shortfall_99'] - g['Expected_Shortfall_99'].shift(5)).fillna(0.0)
        df['Log_Ret_ES_99'] = np.log(
            (df['Expected_Shortfall_99'] + 1e-4) / (g['Expected_Shortfall_99'].shift(1) + 1e-4)
        ).fillna(0.0)
        es_ema21 = g['Expected_Shortfall_99'].transform(lambda s: s.ewm(span=21, min_periods=1, adjust=False).mean())
        df['ES_Accel_21d'] = np.log((df['Expected_Shortfall_99'] + 1e-4) / (es_ema21 + 1e-4)).fillna(0.0)
        df['ES_ZScore_60d'] = g['Expected_Shortfall_99'].transform(
            lambda x: (x - x.rolling(60, min_periods=10).mean()) / x.rolling(60, min_periods=10).std().replace(0, np.nan)
        ).fillna(0.0)
        df['Shock_Padronizado'] = (df['Delta_Spread'] / df['Volatilidade_EGARCH'].replace(0, np.nan)).fillna(0.0)
        pu_max60 = g['PU'].transform(lambda s: s.rolling(60, min_periods=1).max())
        df['PU_Drawdown_60d'] = ((df['PU'] / pu_max60) - 1.0).clip(upper=0.0).fillna(0.0)
        df['Log_Gap_Dias'] = np.log1p(g['Data'].diff().dt.days.clip(lower=0)).fillna(0.0)

        self._volatility_built = True
        return df
