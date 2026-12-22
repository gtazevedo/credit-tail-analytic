import os
import logging
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from typing import Dict, List, Tuple
from credit_tail_analytics.utils import dados_dir, graficos_dir
import warnings

warnings.filterwarnings('ignore')
logging.basicConfig(level=logging.INFO, format='%(asctime)s [%(levelname)s] %(message)s')
logger = logging.getLogger('BacktestFinanceiro')


# ---------------------------------------------------------------------------
# CDI histórico real
# ---------------------------------------------------------------------------

def _load_cdi_diario() -> Dict[pd.Timestamp, float]:
    """
    Carrega a série histórica de CDI diário (taxa ao dia) a partir do macro_data.csv.

    O campo CDI_Anual está em % ao ano base 252. A conversão para taxa diária é:
        cdi_diario = (1 + CDI_Anual / 100) ** (1 / 252) - 1

    Retorna
    -------
    dict : {pd.Timestamp → cdi_diario_float}
        Se o arquivo não existir, retorna {} e o fallback de 10.5% a.a. é usado.
    """
    FALLBACK_CDI_AA = 0.105  # 10.5% ao ano — fallback conservador
    try:
        macro_path = dados_dir() / 'macro_data.csv'
        if not macro_path.exists():
            logger.warning(
                f"macro_data.csv não encontrado em {macro_path}. "
                f"Usando CDI fixo de {FALLBACK_CDI_AA*100:.1f}% a.a."
            )
            return {}

        df_macro = pd.read_csv(macro_path, usecols=['Data', 'CDI_Anual'])
        df_macro['Data'] = pd.to_datetime(df_macro['Data'])
        df_macro = df_macro.dropna(subset=['CDI_Anual'])
        df_macro['CDI_Diario'] = (1 + df_macro['CDI_Anual'] / 100) ** (1 / 252) - 1

        cdi_map = df_macro.set_index('Data')['CDI_Diario'].to_dict()
        logger.info(
            f"CDI histórico carregado: {len(cdi_map)} dias | "
            f"Mín: {df_macro['CDI_Anual'].min():.2f}% a.a. | "
            f"Máx: {df_macro['CDI_Anual'].max():.2f}% a.a."
        )
        return cdi_map

    except Exception as e:
        logger.warning(f"Falha ao carregar CDI histórico: {e}. Usando CDI fixo.")
        return {}


# ---------------------------------------------------------------------------
# Eventos financeiros (juros / amortizações)
# ---------------------------------------------------------------------------

def download_eventos_financeiros() -> pd.DataFrame:
    """
    Tenta carregar o cache de eventos. Se não existir, faz o download via pacote
    debentures_dot_com para obter todos os eventos (juros, amortização, etc).
    """
    cache_path = dados_dir() / 'pu_eventos.csv'
    if cache_path.exists():
        logger.info(f"Carregando eventos do cache: {cache_path}")
        return pd.read_csv(cache_path)

    logger.info("Baixando histórico completo de eventos financeiros (pode demorar)...")
    try:
        from debentures_dot_com.eventos_fin import EventosFinanceiros
        ev = EventosFinanceiros()
        df_ev = ev.pu_eventos(timeout=300)
        if not df_ev.empty:
            col_pu = 'PU   de Evento' if 'PU   de Evento' in df_ev.columns else 'PU de Evento'
            if col_pu in df_ev.columns:
                df_ev['Valor_Evento'] = pd.to_numeric(
                    df_ev[col_pu].astype(str).str.replace(',', '.').str.strip(),
                    errors='coerce'
                ).fillna(0.0)
            else:
                df_ev['Valor_Evento'] = 0.0
            df_ev.to_csv(cache_path, index=False)
            logger.info(f"Eventos salvos no cache em {cache_path}")
        return df_ev
    except Exception as e:
        logger.error(f"Erro ao baixar eventos: {e}")
        return pd.DataFrame()


# ---------------------------------------------------------------------------
# Classe principal
# ---------------------------------------------------------------------------

class BacktestFinanceiro:
    """
    Executa a validação financeira com simulação real de portfólio.

    O CDI histórico real (extraído de macro_data.csv) é utilizado para remunerar
    o caixa das estratégias táticas e do benchmark Buy-and-Hold, eliminando a
    distorção causada pelo uso de uma taxa fixa ao longo do período 2018–2026
    (CDI variou de ≈ 2% a.a. em 2021 até ≈ 13,75% a.a. em 2023).
    """

    # Fallback: (1 + 10.5% a.a.)^(1/252) − 1
    _CDI_FALLBACK_DAILY: float = (1 + 0.105) ** (1 / 252) - 1

    def __init__(self, df_resultados: pd.DataFrame):
        self.df = df_resultados.copy()
        self.df['Data'] = pd.to_datetime(self.df['Data'])
        self.df.sort_values(by=['Ticker', 'Data'], inplace=True)

        # Carrega CDI histórico real
        self._cdi_map: Dict[pd.Timestamp, float] = _load_cdi_diario()

        # Carrega vencimentos do cadastro
        cad_path = dados_dir() / 'cadastro_debentures.csv'
        self.vencimentos = {}
        if cad_path.exists():
            df_cad = pd.read_csv(cad_path, usecols=['Ticker', 'Data_Vencimento'])
            df_cad['Data_Vencimento'] = pd.to_datetime(df_cad['Data_Vencimento'], errors='coerce')
            self.vencimentos = df_cad.dropna(subset=['Data_Vencimento']).set_index('Ticker')['Data_Vencimento'].to_dict()
        else:
            logger.warning("cadastro_debentures.csv não encontrado. Vencimentos serão ignorados.")

        # Incorpora eventos financeiros apenas se o pipeline não os tiver fornecido
        if 'Valor_Evento' not in self.df.columns:
            df_ev = download_eventos_financeiros()
            if not df_ev.empty and 'Data' in df_ev.columns and 'Ativo' in df_ev.columns:
                df_ev['Data'] = pd.to_datetime(df_ev['Data'], format='%d/%m/%Y', errors='coerce')
                df_ev_grouped = df_ev.groupby(['Ativo', 'Data'])['Valor_Evento'].sum().reset_index()
                df_ev_grouped.rename(columns={'Ativo': 'Ticker'}, inplace=True)
                self.df = pd.merge(self.df, df_ev_grouped, on=['Ticker', 'Data'], how='left')
            else:
                self.df['Valor_Evento'] = 0.0
                
        self.df['Valor_Evento'] = self.df['Valor_Evento'].fillna(0.0)

        # Retorno total diário (Mark-to-Market + Evento) com filtro causal de erros grosseiros de PU
        if 'PU' not in self.df.columns:
            logger.warning("Coluna PU não encontrada. Retornos não poderão ser calculados.")
            self.df['PU'] = 1000.0
            self.df['Retorno_Total'] = 0.0
        else:
            pu_vals = self.df['PU'].values
            ev_vals = self.df['Valor_Evento'].values
            tickers_arr = self.df['Ticker'].values
            pu_clean = np.empty(len(self.df), dtype=float)
            prev_ticker = None
            last_valid_pu = np.nan

            for idx_row in range(len(self.df)):
                tk = tickers_arr[idx_row]
                pu = pu_vals[idx_row]
                ev = ev_vals[idx_row]

                if tk != prev_ticker:
                    prev_ticker = tk
                    last_valid_pu = pu if (pd.notna(pu) and pu > 0.0) else np.nan
                    pu_clean[idx_row] = last_valid_pu
                    continue

                if pd.isna(pu) or pu <= 0.0:
                    pu_clean[idx_row] = last_valid_pu
                    continue

                if pd.notna(last_valid_pu) and last_valid_pu > 0.0:
                    is_spike_up = (pu / last_valid_pu) > 3.0
                    is_decimal_drop = (last_valid_pu > 200.0) and (pu < 5.0) and (ev == 0.0)
                    if is_spike_up or is_decimal_drop:
                        pu_clean[idx_row] = last_valid_pu
                        continue

                last_valid_pu = pu
                pu_clean[idx_row] = pu

            self.df['PU_Clean'] = pu_clean
            self.df['PU_Prev'] = self.df.groupby('Ticker')['PU_Clean'].shift(1)
            ret_raw = np.where(
                self.df['PU_Prev'].isna() | (self.df['PU_Prev'] <= 0.0),
                0.0,
                (self.df['PU_Clean'] + self.df['Valor_Evento']) / self.df['PU_Prev'] - 1.0
            )
            self.df['Retorno_Total'] = np.clip(np.nan_to_num(ret_raw, nan=0.0), -0.99, None)

        # Cluster_Ensemble a partir do Credit_Tail_Risk_Score
        if 'Credit_Tail_Risk_Score' in self.df.columns:
            def _categorize(score):
                if pd.isna(score):
                    return 'Inconclusivo'
                if score >= 60:
                    return 'Vermelho'
                elif score >= 35:
                    return 'Amarelo'
                return 'Verde'
            self.df['Cluster_Ensemble'] = self.df['Credit_Tail_Risk_Score'].apply(_categorize)

    def _get_cdi_diario(self, date: pd.Timestamp) -> float:
        """Retorna a taxa CDI diária para uma data, com fallback conservador."""
        return self._cdi_map.get(date, self._CDI_FALLBACK_DAILY)

    # ------------------------------------------------------------------
    # Matrizes de Transição Empíricas
    # ------------------------------------------------------------------

    def plot_matriz_transicao(self):
        logger.info("Gerando Matrizes de Transição Empíricas...")
        for modelo in ['KMeans', 'HMM', 'Ensemble']:
            col = f'Cluster_{modelo}'
            if col not in self.df.columns:
                continue

            self.df[f'{col}_Prev'] = self.df.groupby('Ticker')[col].shift(1)
            mask_valid = (
                self.df[col].isin(['Verde', 'Amarelo', 'Vermelho']) &
                self.df[f'{col}_Prev'].isin(['Verde', 'Amarelo', 'Vermelho'])
            )
            df_valid = self.df[mask_valid]
            if df_valid.empty:
                continue

            trans_counts = pd.crosstab(df_valid[f'{col}_Prev'], df_valid[col], normalize='index')
            ordem = ['Verde', 'Amarelo', 'Vermelho']
            trans_counts = trans_counts.reindex(index=ordem, columns=ordem, fill_value=0.0)

            fig, ax = plt.subplots(figsize=(6, 5))
            sns.heatmap(trans_counts, annot=True, fmt=".1%", cmap="Blues",
                        cbar=False, vmin=0, vmax=1, ax=ax)
            ax.set_title(f'Matriz de Transição Empírica — {modelo}')
            ax.set_ylabel('Estado Atual (t)')
            ax.set_xlabel('Estado Futuro (t+1)')
            plt.tight_layout()

            out_path = graficos_dir() / f'matriz_transicao_{modelo.lower()}.png'
            plt.savefig(str(out_path), dpi=150)
            plt.close()

    def simulate_single_strategy(
        self,
        cluster_col: str,
        stop_regimes: List[str],
        initial_capital: float = 1_000_000.0,
        cure_days: int = 180,
        transaction_cost: float = 0.005,
        meses_payback: int = 3,
    ) -> Tuple[pd.Series, int]:
        """
        Executa simulação completa para uma única estratégia tática, incluindo
        eventos financeiros, vencimentos, CDI diário real e filtro de payback.
        Retorna (curva de patrimônio indexada por Data, número de operações).
        """
        tickers      = self.df['Ticker'].unique()
        datas_unicas = sorted(self.df['Data'].unique())
        capital      = {t: 0.0 for t in tickers}
        cash         = 0.0
        dias_cura    = {t: None for t in tickers}
        dias_verde   = {t: 0 for t in tickers}
        history      = []
        n_operations = 0
        sell_volume  = 0.0
        buy_volume_post = 0.0
        n_sells      = 0
        is_first_day = True
        limite_spread = (transaction_cost * (12.0 / meses_payback)) * 100.0

        # Execução causal em t+1: o sinal gerado ao fechamento de t dispara a ordem no fechamento de t+1
        exec_regime_col = f'_exec_{cluster_col}'
        sim_cols = ['Data', 'Ticker', 'Retorno_Total', cluster_col] + (['Taxa_Ativo'] if 'Taxa_Ativo' in self.df.columns else [])
        df_sim = self.df[sim_cols].copy()
        df_sim[exec_regime_col] = df_sim.groupby('Ticker')[cluster_col].shift(1)
        if 'Taxa_Ativo' in df_sim.columns:
            df_sim['_exec_Taxa_Ativo'] = df_sim.groupby('Ticker')['Taxa_Ativo'].shift(1)

        for current_date, group in df_sim.groupby('Data'):
            curr_ts  = pd.Timestamp(current_date)
            cdi_dia  = self._get_cdi_diario(curr_ts)
            retornos = dict(zip(group['Ticker'], group['Retorno_Total']))
            regimes  = dict(zip(group['Ticker'], group[exec_regime_col]))
            taxas    = dict(zip(group['Ticker'], group['_exec_Taxa_Ativo'])) if '_exec_Taxa_Ativo' in group.columns else {}

            # 0. Liquidação por vencimento
            for t in list(capital.keys()):
                if capital[t] > 0 and t in self.vencimentos:
                    if curr_ts >= self.vencimentos[t]:
                        cash += capital[t]
                        capital[t] = 0.0
                        dias_cura[t] = None
                        dias_verde[t] = 0

            # 1. Mark-to-Market dos ativos alocados
            for t in capital:
                if t in retornos and capital[t] > 0:
                    capital[t] *= (1.0 + retornos[t])

            # 2. Caixa rende CDI real
            cash *= (1.0 + cdi_dia)

            ativos_dia = group['Ticker'].tolist()
            ativos_vigentes = [t for t in ativos_dia if t not in self.vencimentos or curr_ts < self.vencimentos[t]]

            if is_first_day:
                if ativos_vigentes:
                    aporte = initial_capital / len(ativos_vigentes)
                    for t in ativos_vigentes:
                        capital[t] += aporte * (1.0 - transaction_cost)
                        n_operations += 1
                    cash = 0.0
                is_first_day = False
            else:
                # 3. Stop (Venda) — regime Vermelho/Amarelo
                cash_liberado = 0.0
                for t, rgm in regimes.items():
                    if rgm in stop_regimes and capital[t] > 0:
                        dias_cura[t] = 0
                        sell_volume += capital[t]
                        cash_liberado += capital[t] * (1.0 - transaction_cost)
                        capital[t] = 0.0
                        n_operations += 1
                        n_sells += 1

                # Atualiza dias de cura para todos os ativos
                for t in dias_cura:
                    if dias_cura[t] is not None:
                        if t not in regimes or regimes[t] not in stop_regimes:
                            dias_cura[t] += 1

                # Atualiza inércia de dias verdes
                for t, rgm in regimes.items():
                    if rgm == 'Verde':
                        dias_verde[t] += 1
                    else:
                        dias_verde[t] = 0

                cash += cash_liberado

                # 4. Reaplicação (Compra) — regime Verde após quarentena
                elegiveis = []
                for t, rgm in regimes.items():
                    if t in ativos_vigentes and rgm == 'Verde' and (dias_cura[t] is None or dias_cura[t] >= cure_days):
                        if dias_verde[t] >= 15:
                            taxa = taxas.get(t, 0.0)
                            if pd.notna(taxa) and taxa >= limite_spread:
                                elegiveis.append(t)
                if cash > 0.01 and elegiveis:
                    buy_volume_post += cash
                    aporte = cash / len(elegiveis)
                    for t in elegiveis:
                        capital[t] += aporte * (1.0 - transaction_cost)
                        dias_cura[t] = None
                        n_operations += 1
                    cash = 0.0

            history.append(sum(capital.values()) + cash)

        self._last_strategy_stats = {
            'sell_volume': sell_volume,
            'buy_volume_post': buy_volume_post,
            'n_sells': n_sells,
        }
        return pd.Series(history, index=datas_unicas, name=cluster_col), n_operations

    # ------------------------------------------------------------------
    # Simulação de Portfólio
    # ------------------------------------------------------------------

    def simulate_portfolio(
        self,
        initial_capital: float = 1_000_000.0,
        cure_days: int = 180,
        transaction_cost: float = 0.005,
        meses_payback: int = 3,
    ) -> pd.DataFrame:
        """
        Simula portfólio tático para cada modelo (KMeans, HMM, Ensemble) e o
        benchmark Buy-and-Hold. O CDI usado no caixa é o CDI histórico real
        extraído de macro_data.csv (com fallback de 10.5% ao ano).

        Parâmetros
        ----------
        initial_capital : float — capital inicial (padrão R$ 1.000.000)
        cure_days       : int   — dias de quarentena antes de recomprar ativo vermelho

        Retorna
        -------
        pd.DataFrame — curvas de patrimônio acumulado por data (índice) e modelo (colunas)
        """
        logger.info(
            f"Rodando simulação de Portfólio "
            f"(R$ {initial_capital:,.0f}, Cura {cure_days} dias, CDI Real, Eventos Inclusos)..."
        )

        tickers      = self.df['Ticker'].unique()
        datas_unicas = sorted(self.df['Data'].unique())
        df_pnl       = pd.DataFrame(index=datas_unicas)

        # ---------------------------------------------------------------
        # Benchmark: Buy & Hold (CDI real no caixa)
        # ---------------------------------------------------------------
        capital_bnh  = {t: 0.0 for t in tickers}
        cash_bnh     = initial_capital
        history_bnh  = []
        ops_bnh      = 0
        buy_volume_post_bnh = 0.0
        is_first_day = True

        for current_date, group in self.df.groupby('Data'):
            curr_ts = pd.Timestamp(current_date)
            cdi_dia = self._get_cdi_diario(curr_ts)
            retornos = dict(zip(group['Ticker'], group['Retorno_Total']))

            # 1. Liquidação por vencimento (Devolve valor bruto ao caixa, sem custo)
            for t in list(capital_bnh.keys()):
                if capital_bnh[t] > 0 and t in self.vencimentos:
                    if curr_ts >= self.vencimentos[t]:
                        cash_bnh += capital_bnh[t]
                        capital_bnh[t] = 0.0

            # 2. Mark-to-Market dos ativos na carteira
            for t in capital_bnh:
                if t in retornos and capital_bnh[t] > 0:
                    capital_bnh[t] *= (1.0 + retornos[t])
            
            # 3. Caixa rende CDI
            cash_bnh *= (1.0 + cdi_dia)

            # Define ativos vigentes (não vencidos)
            ativos_dia = group['Ticker'].tolist()
            ativos_elegiveis = [t for t in ativos_dia if t not in self.vencimentos or curr_ts < self.vencimentos[t]]

            if is_first_day:
                if ativos_elegiveis:
                    aporte = cash_bnh / len(ativos_elegiveis)
                    for t in ativos_elegiveis:
                        capital_bnh[t] += aporte * (1.0 - transaction_cost)
                        ops_bnh += 1
                    cash_bnh = 0.0
                is_first_day = False
            else:
                # 4. Reaplicação de caixa gerado por vencimentos
                if cash_bnh > 0.01 and ativos_elegiveis:
                    buy_volume_post_bnh += cash_bnh
                    aporte = cash_bnh / len(ativos_elegiveis)
                    for t in ativos_elegiveis:
                        capital_bnh[t] += aporte * (1.0 - transaction_cost)
                        ops_bnh += 1
                    cash_bnh = 0.0

            history_bnh.append(sum(capital_bnh.values()) + cash_bnh)

        df_pnl['BnH_Cum'] = history_bnh
        self.operation_counts: Dict[str, int] = {'BnH': ops_bnh}
        self.turnover_stats: Dict[str, Dict[str, float]] = {
            'BnH': {'sell_volume': 0.0, 'buy_volume_post': buy_volume_post_bnh, 'n_sells': 0}
        }

        # ---------------------------------------------------------------
        # Alocadores táticos — CDI real no caixa
        # ---------------------------------------------------------------
        model_configs = [
            ('KMeans', ['Vermelho']),
            ('HMM', ['Vermelho']),
            ('Ensemble', ['Vermelho']),
            ('KMeans_Amarelo', ['Vermelho', 'Amarelo']),
            ('HMM_Amarelo', ['Vermelho', 'Amarelo']),
            ('Ensemble_Amarelo', ['Vermelho', 'Amarelo'])
        ]
        
        for config_name, stop_regimes in model_configs:
            col_base = config_name.replace('_Amarelo', '')
            col = f'Cluster_{col_base}'
            if col not in self.df.columns:
                continue

            equity_series, n_ops = self.simulate_single_strategy(
                cluster_col=col,
                stop_regimes=stop_regimes,
                initial_capital=initial_capital,
                cure_days=cure_days,
                transaction_cost=transaction_cost,
                meses_payback=meses_payback,
            )
            df_pnl[f'{config_name}_Cum'] = equity_series.values
            self.operation_counts[config_name] = n_ops
            self.turnover_stats[config_name] = dict(getattr(self, '_last_strategy_stats', {}))

        # ---------------------------------------------------------------
        # Gráfico das curvas de PnL (hierarquia visual + rótulos finais)
        # ---------------------------------------------------------------
        from matplotlib.ticker import FuncFormatter
        plt.rcParams['font.sans-serif'] = ['Arial', 'DejaVu Sans']
        fig, ax = plt.subplots(figsize=(6.6, 3.6))
        estilos = {
            'HMM_Amarelo_Cum':      ('#1b7837', '-',  'HMM (Vende Amarelo)',      2.0, 1.00, 5),
            'HMM_Cum':              ('#5aae61', '-.', 'HMM (Vende Vermelho)',     1.25, 0.80, 3),
            'KMeans_Amarelo_Cum':   ('#c0392b', '-',  'K-Means (Vende Amarelo)',  1.3, 0.82, 4),
            'KMeans_Cum':           ('#e67e22', ':',  'K-Means (Vende Vermelho)', 1.4, 0.90, 3),
            'Ensemble_Cum':         ('#1f5aa6', '-',  'Ensemble (Vende Vermelho)',1.9, 1.00, 5),
            'Ensemble_Amarelo_Cum': ('#6baed6', '-.', 'Ensemble (Vende Amarelo)', 1.25, 0.85, 3),
            'BnH_Cum':              ('#222222', '--', 'Benchmark (Buy & Hold)',   1.6, 0.95, 4),
        }
        end_points = []
        last_dt = df_pnl.index[-1]
        for col, (cor, ls, label, lw, alpha_v, zo) in estilos.items():
            if col in df_pnl.columns:
                ax.plot(df_pnl.index, df_pnl[col], label=label, color=cor,
                        linestyle=ls, linewidth=lw, alpha=alpha_v, zorder=zo)
                final_val = float(df_pnl[col].iloc[-1])
                start_val = float(df_pnl[col].iloc[0])
                ret_pct = (final_val / start_val - 1.0) * 100.0
                end_points.append((final_val, cor, f"+{ret_pct:.1f}%".replace('.', ','), zo))

        # Afastamento vertical mínimo para evitar sobreposição entre rótulos finais
        end_points.sort(key=lambda item: item[0])
        min_gap = 0.0175 * initial_capital
        adjusted_y = []
        for y_val, cor, txt, zo in end_points:
            if adjusted_y and (y_val - adjusted_y[-1]) < min_gap:
                y_val = adjusted_y[-1] + min_gap
            adjusted_y.append(y_val)
            ax.annotate(
                txt,
                xy=(last_dt, y_val),
                xytext=(6, 0),
                textcoords='offset points',
                va='center', ha='left',
                fontsize=8.5, fontweight='bold' if zo >= 5 else 'normal',
                color=cor,
                clip_on=False,
            )

        ax.set_xlim(df_pnl.index[0], last_dt + pd.Timedelta(days=145))
        ax.set_ylabel('Patrimônio (R$ milhões)', fontsize=9.5)
        ax.set_xlabel('Data', fontsize=9.5)
        ax.tick_params(axis='both', labelsize=8.5)
        ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v/1e6:.2f}".replace('.', ',')))
        ax.grid(axis='y', alpha=0.28)
        ax.grid(axis='x', alpha=0.18)
        ax.spines['top'].set_visible(False)
        ax.spines['right'].set_visible(False)
        ax.legend(loc='upper left', fontsize=8.0, frameon=True, framealpha=0.92)
        plt.tight_layout()

        out_path = graficos_dir() / 'backtest_pnl_portfolio.png'
        plt.savefig(str(out_path), dpi=300, bbox_inches='tight')
        plt.close()
        logger.info(f"Curvas de PnL salvas em {out_path}")

        # ---------------------------------------------------------------
        # Métricas financeiras
        # ---------------------------------------------------------------
        df_metrics = self.compute_performance_metrics(df_pnl)
        logger.info(f"\n{df_metrics.to_string()}")

        # Teste de significância estatística (Block Bootstrap automático)
        logger.info("Iniciando Bootstrap de significância estatística...")
        df_bootstrap = self.bootstrap_significance_test(df_pnl)
        logger.info(f"\n{df_bootstrap.to_string()}")

        return df_pnl

    # ------------------------------------------------------------------
    # Métricas de Performance
    # ------------------------------------------------------------------

    def compute_performance_metrics(self, df_pnl: pd.DataFrame) -> pd.DataFrame:
        """
        Calcula métricas financeiras padrão para cada estratégia simulada.

        Métricas calculadas
        -------------------
        - Retorno_Total_%       : retorno acumulado total do período
        - CAGR_%                : Compound Annual Growth Rate (retorno anualizado)
        - Volatilidade_Anual_%  : std dos retornos diários × √252 × 100
        - Sharpe_Ratio          : (retorno médio diário − CDI médio diário) / vol_diária × √252
        - Max_Drawdown_%        : maior queda pico-a-vale em % do pico
        - Calmar_Ratio          : CAGR% / |Max_Drawdown%|
        - CDI_Medio_Anual_%     : CDI médio do período (como referência de risk-free)

        Parâmetros
        ----------
        df_pnl : pd.DataFrame — curvas de patrimônio (índice = datas, colunas = estratégias)

        Retorna
        -------
        pd.DataFrame com linhas = estratégias, colunas = métricas
        """
        registros = []

        # CDI médio diário e CDI acumulado nominal do período como referências
        datas_pnl  = pd.to_datetime(df_pnl.index)
        cdi_diarios = [self._get_cdi_diario(d) for d in datas_pnl]
        rf_medio    = float(np.mean(cdi_diarios)) if cdi_diarios else self._CDI_FALLBACK_DAILY
        cdi_acumulado_pct = (float(np.prod([1.0 + r for r in cdi_diarios])) - 1.0) * 100.0 if cdi_diarios else np.nan

        for col in df_pnl.columns:
            serie = df_pnl[col].dropna()
            if len(serie) < 2:
                continue

            retornos_diarios = serie.pct_change().dropna()
            n_dias  = len(serie)
            n_anos  = n_dias / 252.0

            retorno_total = (serie.iloc[-1] / serie.iloc[0] - 1) * 100
            cagr          = ((serie.iloc[-1] / serie.iloc[0]) ** (1 / n_anos) - 1) * 100
            vol_anual     = retornos_diarios.std() * np.sqrt(252) * 100

            # Sharpe: excesso de retorno diário médio / vol diária × √252
            excesso_medio = retornos_diarios.mean() - rf_medio
            vol_diaria    = retornos_diarios.std()
            sharpe        = (excesso_medio / vol_diaria * np.sqrt(252)) if vol_diaria > 0 else np.nan

            # Max Drawdown pico-a-vale
            acum_max  = serie.cummax()
            drawdowns = (serie - acum_max) / acum_max * 100
            max_dd    = drawdowns.min()

            calmar = (cagr / abs(max_dd)) if max_dd < 0 else np.nan
            avg_nav = float(serie.mean())
            nome = col.replace('_Cum', '')
            tstats = getattr(self, 'turnover_stats', {}).get(nome, {})
            sell_vol = float(tstats.get('sell_volume', 0.0))
            buy_vol_post = float(tstats.get('buy_volume_post', 0.0))
            turnover_anual = (
                (((sell_vol + buy_vol_post) / 2.0) / (avg_nav * n_anos) * 100.0)
                if (avg_nav > 0 and n_anos > 0)
                else np.nan
            )

            registros.append({
                'Estrategia':           nome,
                'Retorno_Total_%':      round(retorno_total, 2),
                'CAGR_%':               round(cagr, 2),
                'Volatilidade_Anual_%': round(vol_anual, 2),
                'Sharpe_Ratio':         round(sharpe, 3) if not np.isnan(sharpe) else np.nan,
                'Max_Drawdown_%':       round(max_dd, 2),
                'Calmar_Ratio':         round(calmar, 3) if not np.isnan(calmar) else np.nan,
                'Turnover_Anual_%':     round(turnover_anual, 2) if not np.isnan(turnover_anual) else np.nan,
                'Num_Vendas':           int(tstats.get('n_sells', 0)),
                'Num_Operacoes':        int(getattr(self, 'operation_counts', {}).get(nome, 0)),
                'CDI_Medio_Anual_%':    round(rf_medio * 252 * 100, 2),
                'CDI_Acumulado_%':      round(cdi_acumulado_pct, 2) if not np.isnan(cdi_acumulado_pct) else np.nan,
            })

        df_metrics = pd.DataFrame(registros).set_index('Estrategia')

        out_path = dados_dir() / 'metricas_backtest.csv'
        df_metrics.to_csv(out_path)
        logger.info(f"Métricas de performance salvas em {out_path}")

        return df_metrics

    # ------------------------------------------------------------------
    # Significância Estatística — Moving Block Bootstrap
    # ------------------------------------------------------------------

    def bootstrap_significance_test(
        self,
        df_pnl: pd.DataFrame,
        benchmark_col: str = 'BnH_Cum',
        n_bootstrap: int = 10_000,
        block_size: int = 20,
        alpha: float = 0.05,
        random_state: int = 42,
    ) -> pd.DataFrame:
        """
        Testa se o retorno das estratégias ativas é estatisticamente superior ao
        Buy-and-Hold via Moving Block Bootstrap em blocos fixos (Künsch, 1989).

        Hipóteses
        ---------
        H0 : Retorno_Estrategia_Media <= Retorno_BnH_Media
             (a estratégia não supera o benchmark)
        H1 : Retorno_Estrategia_Media >  Retorno_BnH_Media
             (a estratégia supera o benchmark — teste unilateral à direita)

        O p-valor reportado é a proporção de amostras bootstrap em que o
        retorno médio da estratégia é IGUAL OU MENOR que o do benchmark.
        Rejeita-se H0 quando p-valor < alpha.

        Parâmetros
        ----------
        df_pnl        : pd.DataFrame — curvas de patrimônio acumulado
        benchmark_col : str   — coluna do benchmark (padrão 'BnH_Cum')
        n_bootstrap   : int   — número de amostras bootstrap (padrão 10.000)
        block_size    : int   — tamanho médio dos blocos. Padrão 20 dias úteis
                                (~1 mês), capturando autocorrelação de curto prazo.
        alpha         : float — nível de significância (padrão 0.05)
        random_state  : int   — semente para reprodutibilidade

        Retorna
        -------
        pd.DataFrame com colunas:
            Estrategia, Retorno_Obs_%, Retorno_BnH_%,
            Diferenca_Obs_%, p_valor, Significativo,
            IC_95_Inferior_%, IC_95_Superior_%
        """
        rng = np.random.default_rng(random_state)

        if benchmark_col not in df_pnl.columns:
            logger.warning(f"Coluna benchmark '{benchmark_col}' não encontrada. Pulando bootstrap.")
            return pd.DataFrame()

        # Retornos diários do benchmark
        ret_bnh = df_pnl[benchmark_col].pct_change().dropna().values
        n = len(ret_bnh)

        if n < block_size * 2:
            logger.warning("Série muito curta para o bootstrap. Pulando.")
            return pd.DataFrame()

        estrategias = [c for c in df_pnl.columns if c != benchmark_col]
        resultados = []

        for col in estrategias:
            serie = df_pnl[col].dropna()
            if len(serie) < 2:
                continue

            ret_estrategia = serie.pct_change().dropna().values
            # Alinha com benchmark (trunca no mínimo)
            min_len = min(len(ret_estrategia), len(ret_bnh))
            r_e = ret_estrategia[:min_len]
            r_b = ret_bnh[:min_len]

            # Diferença observada de retorno médio diário (anualizada)
            diff_obs = (r_e.mean() - r_b.mean()) * 252 * 100  # em % ao ano
            ret_e_obs = r_e.mean() * 252 * 100
            ret_b_obs = r_b.mean() * 252 * 100

            # ----------------------------------------------------------
            # Block Bootstrap: reamostrar blocos contíguos de retornos
            # Preserva a estrutura de autocorrelação temporal (clustering)
            # ----------------------------------------------------------
            diffs_boot = []
            n_blocos = int(np.ceil(min_len / block_size))

            for _ in range(n_bootstrap):
                # Índices de início de cada bloco (selecionados aleatoriamente)
                starts = rng.integers(0, min_len - block_size + 1, size=n_blocos)
                idx_boot = np.concatenate(
                    [np.arange(s, min(s + block_size, min_len)) for s in starts]
                )[:min_len]

                r_e_boot = r_e[idx_boot]
                r_b_boot = r_b[idx_boot]
                diff_boot = (r_e_boot.mean() - r_b_boot.mean()) * 252 * 100
                diffs_boot.append(diff_boot)

            diffs_boot = np.array(diffs_boot)

            # p-valor unilateral (H0: diff <= 0)
            p_valor = float(np.mean(diffs_boot <= 0))

            # Intervalo de confiança 95% (percentil)
            ic_inf = float(np.percentile(diffs_boot, 2.5))
            ic_sup = float(np.percentile(diffs_boot, 97.5))

            significativo = p_valor < alpha
            nome = col.replace('_Cum', '')

            resultados.append({
                'Estrategia':          nome,
                'Retorno_Obs_%aa':     round(ret_e_obs, 2),
                'Retorno_BnH_%aa':     round(ret_b_obs, 2),
                'Diferenca_Obs_%aa':   round(diff_obs, 2),
                'p_valor':             round(p_valor, 4),
                'Significativo':       significativo,
                'IC_95_Inferior_%aa':  round(ic_inf, 2),
                'IC_95_Superior_%aa':  round(ic_sup, 2),
                'H0':                  'Rejeitada' if significativo else 'Nao Rejeitada',
            })

        df_boot = pd.DataFrame(resultados)

        if df_boot.empty:
            return df_boot

        # Salva CSV
        out_csv = dados_dir() / 'bootstrap_significance.csv'
        df_boot.to_csv(out_csv, index=False)
        logger.info(f"Resultados bootstrap salvos em {out_csv}")

        # Gráfico de forest plot (diferença ± IC)
        self._plot_bootstrap(df_boot, alpha=alpha)

        return df_boot

    def _plot_bootstrap(
        self, df_boot: pd.DataFrame, alpha: float = 0.05
    ) -> None:
        """Gera forest plot das diferenças de retorno vs benchmark com IC 95%."""
        from matplotlib.ticker import FuncFormatter
        from matplotlib.patches import Patch
        from matplotlib.lines import Line2D
        plt.rcParams['font.sans-serif'] = ['Arial', 'DejaVu Sans']
        df_plot = df_boot.copy().sort_values('Diferenca_Obs_%aa', ascending=True)
        label_map = {
            'HMM_Amarelo': 'HMM (Vende Amarelo)',
            'HMM': 'HMM (Vende Vermelho)',
            'KMeans_Amarelo': 'K-Means (Vende Amarelo)',
            'KMeans': 'K-Means (Vende Vermelho)',
            'Ensemble': 'Ensemble (Vende Vermelho)',
            'Ensemble_Amarelo': 'Ensemble (Vende Amarelo)',
        }
        y_labels = [label_map.get(s, s) for s in df_plot['Estrategia']]

        fig, ax = plt.subplots(figsize=(6.5, 3.3))

        cores = ['#27ae60' if sig else '#e74c3c' for sig in df_plot['Significativo']]
        y_pos = np.arange(len(df_plot))

        # Barras de erro (IC 95%)
        ax.barh(
            y_pos,
            df_plot['Diferenca_Obs_%aa'],
            xerr=[
                df_plot['Diferenca_Obs_%aa'] - df_plot['IC_95_Inferior_%aa'],
                df_plot['IC_95_Superior_%aa'] - df_plot['Diferenca_Obs_%aa']
            ],
            align='center',
            color=cores,
            alpha=0.82,
            edgecolor='white',
            capsize=3.5,
            height=0.58,
        )

        # Linha de referência H0 = 0
        line_h0 = ax.axvline(x=0, color='black', linewidth=1.3, linestyle='--', label='H0: Diferença = 0')

        # Rótulos de p-valor com vírgula decimal
        for i, (_, row) in enumerate(df_plot.iterrows()):
            p_fmt = f"{row['p_valor']:.3f}".replace('.', ',')
            label = f"p={p_fmt}" + (" *" if row['Significativo'] else "")
            ax.text(
                row['IC_95_Superior_%aa'] + 0.14,
                i, label, va='center', fontsize=8.5,
                color='#27ae60' if row['Significativo'] else '#e74c3c'
            )

        x_min = min(float(df_plot['IC_95_Inferior_%aa'].min()), 0.0)
        x_max = max(float(df_plot['IC_95_Superior_%aa'].max()), 0.0)
        ax.set_xlim(x_min - 0.5, x_max + 2.2)
        ax.xaxis.set_major_formatter(FuncFormatter(lambda x, _: f"{x:.1f}".replace('.', ',') if abs(x % 1) > 1e-6 else f"{int(round(x))}"))

        ax.set_yticks(y_pos)
        ax.set_yticklabels(y_labels, fontsize=8.5)
        ax.set_xlabel('Diferença de Retorno vs Buy-and-Hold (% a.a.)', fontsize=9.5)
        ax.tick_params(axis='x', labelsize=8.5)
        alpha_fmt = f"{alpha:.2f}".replace('.', ',')
        ax.grid(axis='x', alpha=0.3)
        ax.spines['top'].set_visible(False)
        ax.spines['right'].set_visible(False)
        legend_handles = [
            Patch(facecolor='#27ae60', alpha=0.82, label=f'Rejeita H0 (p unilateral < {alpha_fmt})'),
            Patch(facecolor='#e74c3c', alpha=0.82, label='Não Rejeita H0'),
            Line2D([0], [0], color='black', linewidth=1.3, marker='|', markersize=7, label='IC 95% bilateral (2,5%–97,5%)'),
            line_h0,
        ]
        ax.legend(handles=legend_handles, loc='lower right', fontsize=7.6)
        plt.tight_layout()

        out_path = graficos_dir() / 'bootstrap_significance.png'
        plt.savefig(str(out_path), dpi=300, bbox_inches='tight')
        plt.close()
        logger.info(f"Forest plot do bootstrap salvo em {out_path}")


if __name__ == '__main__':
    res_path = dados_dir() / 'resultado_frequentist_engine.csv'
    if res_path.exists():
        df_res = pd.read_csv(res_path)
        bt = BacktestFinanceiro(df_res)
        bt.plot_matriz_transicao()
        bt.simulate_portfolio()
        bt.generate_early_warning_score()
    else:
        logger.error(f"Arquivo não encontrado: {res_path}. Rode o engine primeiro.")
