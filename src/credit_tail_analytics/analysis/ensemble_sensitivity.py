import logging
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.colors as mcolors
import seaborn as sns
from typing import Optional
from credit_tail_analytics.analysis.backtest_financeiro import BacktestFinanceiro
from credit_tail_analytics.utils import graficos_dir
import sys
import os

logger = logging.getLogger('EnsembleSensitivity')
logging.basicConfig(level=logging.INFO, format='%(asctime)s [%(levelname)s] %(message)s')


class EnsembleSensitivity:
    '''
    Analise de sensibilidade dos pesos ponderados do modelo Ensemble.

    Para cada par de pesos (w_hmm, w_kmeans) com w_hmm + w_kmeans = 1,
    reconstroi o Credit_Tail_Risk_Score e recalcula o portfolio completo,
    reportando as metricas financeiras de cada configuracao.

    Parametros
    ----------
    df_resultados : pd.DataFrame
        DataFrame com colunas Prob_Crise_HMM, Prob_Crise_KMeans e demais
        colunas necessarias para o BacktestFinanceiro (PU, Retorno_Total, etc.)
    step : float
        Passo da grade de pesos. Padrao 0.10 (10 em 10%).
    ema_window : int
        Janela da EMA suavizadora aplicada ao score sintetico. Padrao 21 (alinhado ao risk_pipeline.py).
    score_threshold_vermelho : float
        Limiar de score para Vermelho (0-100). Padrao 60.
    score_threshold_amarelo : float
        Limiar de score para Amarelo (0-100). Padrao 35.
    transaction_cost : float
        Custo de transacao por operacao. Padrao 0.005 (0,5%).
    cure_days : int
        Dias de quarentena antes de recomprar um ativo vendido. Padrao 180.
    '''

    def __init__(
        self,
        df_resultados: pd.DataFrame,
        step: float = 0.10,
        ema_window: int = 21,
        score_threshold_vermelho: float = 60.0,
        score_threshold_amarelo: float = 35.0,
        transaction_cost: float = 0.005,
        cure_days: int = 180,
    ):
        self.df_base = df_resultados.copy()
        self.df_base['Data'] = pd.to_datetime(self.df_base['Data'])
        self.df_base.sort_values(['Ticker', 'Data'], inplace=True)
        self.step = step
        self.ema_window = ema_window
        self.thr_verm = score_threshold_vermelho
        self.thr_amar = score_threshold_amarelo
        self.transaction_cost = transaction_cost
        self.cure_days = cure_days

        required = {'Prob_Crise_HMM', 'Prob_Crise_KMeans', 'Ticker', 'Data'}
        missing = required - set(self.df_base.columns)
        if missing:
            raise ValueError(
                f'O DataFrame nao contem as colunas obrigatorias: {missing}. '
                'Verifique se o pipeline de modelos foi executado antes desta analise.'
            )

        # Instancia o motor oficial uma única vez (eventos, vencimentos, CDI real e limpeza de PU)
        self._bt = BacktestFinanceiro(self.df_base)

    def _build_score(self, df: pd.DataFrame, w_hmm: float) -> pd.DataFrame:
        '''Reconstroi o Credit_Tail_Risk_Score para um dado peso w_hmm.'''
        w_km = 1.0 - w_hmm

        df = df.copy()
        df['_Score_Raw'] = (
            w_hmm * df['Prob_Crise_HMM'].fillna(0.0) + w_km * df['Prob_Crise_KMeans'].fillna(0.0)
        ) * 100.0

        df['Credit_Tail_Risk_Score'] = (
            df.groupby('Ticker')['_Score_Raw']
            .transform(lambda s: s.ewm(span=self.ema_window, min_periods=1, adjust=False).mean())
        )

        def _categorize(score):
            if pd.isna(score):
                return 'Inconclusivo'
            if score >= self.thr_verm:
                return 'Vermelho'
            if score >= self.thr_amar:
                return 'Amarelo'
            return 'Verde'

        df['Cluster_Ensemble'] = df['Credit_Tail_Risk_Score'].apply(_categorize)
        return df

    @staticmethod
    def _compute_metrics(equity_curve: pd.Series) -> dict:
        '''Calcula CAGR, Max Drawdown e Calmar Ratio.'''
        if len(equity_curve) < 2:
            return {'CAGR_%': float('nan'), 'Max_Drawdown_%': float('nan'), 'Calmar_Ratio': float('nan')}

        n_anos = len(equity_curve) / 252.0
        ret_total = equity_curve.iloc[-1] / equity_curve.iloc[0]
        cagr = (ret_total ** (1.0 / n_anos) - 1.0) * 100.0

        acum_max = equity_curve.cummax()
        drawdowns = (equity_curve - acum_max) / acum_max * 100.0
        max_dd = drawdowns.min()
        calmar = (cagr / abs(max_dd)) if max_dd < 0 else float('nan')

        return {'CAGR_%': round(cagr, 3), 'Max_Drawdown_%': round(max_dd, 3), 'Calmar_Ratio': round(calmar, 4)}

    def run(
        self,
        initial_capital: float = 1_000_000.0,
        stop_mode: str = 'Vermelho',
    ) -> pd.DataFrame:
        '''
        Executa a grade completa de pesos usando o motor oficial do BacktestFinanceiro.

        Parametros
        ----------
        initial_capital : float
        stop_mode       : 'Vermelho' ou 'Amarelo'

        Retorna
        -------
        pd.DataFrame com colunas: w_HMM, w_KMeans, CAGR_%, Max_Drawdown_%, Calmar_Ratio
        '''
        stop_regimes = ['Vermelho'] if stop_mode == 'Vermelho' else ['Vermelho', 'Amarelo']
        pesos = [round(p, 2) for p in np.arange(0.0, 1.0 + self.step / 2, self.step) if 0.0 <= round(p, 2) <= 1.0]

        resultados = []
        logger.info(f'Iniciando grade de sensibilidade: {len(pesos)} configuracoes | modo={stop_mode}')

        for w_hmm in pesos:
            logger.info(f'  Testando w_HMM={w_hmm:.2f} / w_KMeans={1-w_hmm:.2f} ...')
            df_w = self._build_score(self._bt.df, w_hmm=w_hmm)
            self._bt.df['Cluster_Ensemble'] = df_w['Cluster_Ensemble'].values
            equity, _ = self._bt.simulate_single_strategy(
                cluster_col='Cluster_Ensemble',
                stop_regimes=stop_regimes,
                initial_capital=initial_capital,
                cure_days=self.cure_days,
                transaction_cost=self.transaction_cost,
            )
            metrics = self._compute_metrics(equity)
            resultados.append({'w_HMM': w_hmm, 'w_KMeans': round(1 - w_hmm, 2), **metrics})

        df_grade = pd.DataFrame(resultados)
        self._plot_sensitivity(df_grade, stop_mode=stop_mode)
        return df_grade

    def _plot_sensitivity(self, df_grade: pd.DataFrame, stop_mode: str) -> None:
        '''Gera grafico de barras empilhado (3x1) com resultados da grade de sensibilidade.'''
        from matplotlib.ticker import FuncFormatter
        plt.rcParams['font.sans-serif'] = ['Arial', 'DejaVu Sans']
        fig, axes = plt.subplots(3, 1, figsize=(6.5, 4.8), sharex=True)

        best_pos = int(np.argmax(df_grade['Calmar_Ratio'].values))
        idx_best = df_grade['Calmar_Ratio'].idxmax()
        x_labels = [f"{int(round(w * 100))}/{int(round((1 - w) * 100))}" for w in df_grade['w_HMM']]

        metricas = [
            ('CAGR_%', 'CAGR (%)', 'steelblue', 2),
            ('Max_Drawdown_%', 'Max Drawdown (%)', 'firebrick', 2),
            ('Calmar_Ratio', 'Calmar Ratio', 'darkgreen', 3),
        ]

        for ax, (col, label, cor, decs) in zip(axes, metricas):
            vals = df_grade[col].values
            bars = ax.bar(x_labels, vals, color=cor, alpha=0.72, edgecolor='white')
            bars[best_pos].set_alpha(0.95)
            bars[best_pos].set_edgecolor('black')
            bars[best_pos].set_linewidth(1.0)

            ax.set_ylabel(label, fontsize=9)
            ax.set_title(label, fontsize=9.5, fontweight='bold', pad=4)
            ax.yaxis.set_major_formatter(FuncFormatter(lambda y, _: f"{y:g}".replace('.', ',')))
            ax.tick_params(axis='y', labelsize=8.5)
            ax.grid(axis='y', alpha=0.3)

            max_v = float(np.max(vals))
            min_v = float(np.min(vals))
            if min_v < 0 and max_v <= 0:
                ax.set_ylim(min_v * 1.28, 0)
            else:
                ax.set_ylim(0, max_v * 1.24)

            for i, (bar, v) in enumerate(zip(bars, vals)):
                v_num = float(v)
                lbl = f"{v_num:.{decs}f}".replace('.', ',')
                weight = 'bold' if i == best_pos else 'normal'
                if v_num >= 0:
                    y_pos = v_num + max_v * 0.025
                    va = 'bottom'
                else:
                    y_pos = v_num - abs(min_v) * 0.03
                    va = 'top'
                ax.text(
                    bar.get_x() + bar.get_width() / 2,
                    y_pos,
                    lbl,
                    ha='center',
                    va=va,
                    fontsize=8.0,
                    fontweight=weight,
                )

        regra_lbl = 'Vende Amarelo' if stop_mode == 'Amarelo' else 'Vende Vermelho'
        axes[-1].set_xlabel(
            f'Ponderação do Ensemble (% HMM / % K-Means) — Regra {regra_lbl}',
            fontsize=9.0,
            fontweight='bold',
        )
        axes[-1].tick_params(axis='x', rotation=0, labelsize=8.0)
        for idx_tick, tick_lbl in enumerate(axes[-1].get_xticklabels()):
            if idx_tick == best_pos:
                tick_lbl.set_fontweight('bold')

        plt.tight_layout(h_pad=0.8)
        out_path = str(graficos_dir() / f'sensitivity_ensemble_{stop_mode.lower()}.png')
        plt.savefig(out_path, dpi=300, bbox_inches='tight')
        plt.close()
        logger.info(f'Grafico de sensibilidade salvo em {out_path}')

        # Log da tabela
        logger.info(f'\nResultado Otimo (Calmar): w_HMM={df_grade.loc[idx_best, "w_HMM"]}, {df_grade.loc[idx_best].to_dict()}')
        logger.info(f'\nTabela completa:\n{df_grade.to_string(index=False)}')


if __name__ == '__main__':
    print('EnsembleSensitivity: modulo carregado com sucesso.')
    print('Para executar, importe e instancie a classe com um df_resultados valido.')
