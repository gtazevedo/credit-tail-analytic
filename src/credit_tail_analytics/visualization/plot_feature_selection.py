import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
from pathlib import Path

def plot_borda_ranking():
    # Estilo
    plt.style.use('seaborn-v0_8-whitegrid')
    plt.rcParams['font.sans-serif'] = ['Arial', 'DejaVu Sans']
    
    df = pd.read_csv('dados/feature_selection_metrics.csv')
    
    # Pegar as Top 5
    top_df = df.head(5).copy()
    
    # Rótulos amigáveis com quebra acima de 34 caracteres
    labels = []
    for feats in top_df['Features']:
        f_list = [f.replace('_', ' ') for f in feats.split(', ')]
        text = " + ".join(f_list)
        if len(text) > 34:
            mid = len(text) // 2
            candidates = [i for i, ch in enumerate(text) if ch == '+']
            if candidates:
                idx = min(candidates, key=lambda pos: abs(pos - mid))
                text = text[:idx].rstrip() + '\n+ ' + text[idx+1:].lstrip()
        labels.append(text)
    
    top_df['Label'] = labels
    
    # Inverter para o gráfico de barras horizontais
    top_df = top_df.iloc[::-1]
    
    fig, ax = plt.subplots(figsize=(6.8, 3.15))
    from matplotlib.patches import Patch

    adopted_key = 'Taxa_ZScore, Expected_Shortfall_99, ES_Lag5_Diff'
    is_adopted = top_df['Features'].str.strip() == adopted_key
    colors = ['#174A7E' if ad else '#A8C6FA' for ad in is_adopted]

    bars = ax.barh(top_df['Label'], top_df['Borda_Score'], color=colors, edgecolor='black', linewidth=0.7)

    borda_max = float(top_df['Borda_Score'].max())
    offset = max(borda_max * 0.018, 1.0)

    # Textos dentro e fora das barras
    for bar, (_, row), ad in zip(bars, top_df.iterrows(), is_adopted):
        width = bar.get_width()
        inner_txt = f"Borda: {row['Borda_Score']:.0f} (Adotado)" if ad else f"Borda: {row['Borda_Score']:.0f}"
        inner_color = 'white' if ad else '#0F2D5F'
        ax.text(width - offset, bar.get_y() + bar.get_height()/2,
                inner_txt,
                ha='right', va='center', color=inner_color, fontweight='bold', fontsize=8.3)

        sil_str = f"{row['Silhouette_Score']:.3f}".replace('.', ',')
        dbi_str = f"{row['Davies_Bouldin']:.3f}".replace('.', ',')
        metrics_text = f"Silh: {sil_str} | DBI: {dbi_str}"
        ax.text(width + offset, bar.get_y() + bar.get_height()/2,
                metrics_text,
                ha='left', va='center', color='black', fontsize=8.2)

    ax.set_xlabel('Borda Score', fontweight='bold', fontsize=9.5)

    ax.set_xlim(0, borda_max * 1.50)
    ax.tick_params(axis='y', labelsize=8.5)
    ax.tick_params(axis='x', labelsize=8.5)

    ax.spines['top'].set_visible(False)
    ax.spines['right'].set_visible(False)

    legend_handles = [
        Patch(facecolor='#174A7E', edgecolor='black', linewidth=0.6, label='Trio adotado (spread e cauda)'),
        Patch(facecolor='#A8C6FA', edgecolor='black', linewidth=0.6, label='Demais candidatos Top 5'),
    ]
    ax.legend(handles=legend_handles, loc='lower center', bbox_to_anchor=(0.48, 1.01),
              ncol=2, frameon=False, fontsize=8.2)
    
    plt.tight_layout()
    out_path = Path('graficos/feature_selection_ranking.png')
    plt.savefig(out_path, dpi=300, bbox_inches='tight')
    plt.close()
    print(f"Gráfico salvo com sucesso em {out_path}")

if __name__ == '__main__':
    plot_borda_ranking()
