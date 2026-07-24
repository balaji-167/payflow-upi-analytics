"""
PayFlow User Segmentation — K-Means
=====================================
Segments users into behavioral clusters using the same RFM + engagement
features built for the churn model. `churned` is deliberately excluded
from the clustering itself (segmentation should group people by behavior,
not by the label we're trying to explain) — but it IS used afterward to
profile each cluster, since "which segments churn most" is the actual
business question.
"""
import pandas as pd
import numpy as np
from sklearn.preprocessing import StandardScaler
from sklearn.cluster import KMeans
from sklearn.metrics import silhouette_score

OUT = r"C:\Users\Madhu\Desktop\Balaji Reddy\payflow_capstone"
feat = pd.read_csv(f"{OUT}/payflow_churn_features.csv")
cluster_features = [
    "recency_days", "frequency_txn_count", "monetary_total", "monetary_avg",
    "tenure_days", "failure_rate", "session_count",
    "completed_session_rate", "avg_session_duration",
]
X = feat[cluster_features].copy()

scaler = StandardScaler()
X_scaled = scaler.fit_transform(X)

# ---- justify k=4: elbow method (inertia) + silhouette score across a range ----
print("=== Choosing k: inertia (elbow) and silhouette score ===")
results = []
for k in range(2, 8):
    km = KMeans(n_clusters=k, random_state=42, n_init=10)
    labels = km.fit_predict(X_scaled)
    sil = silhouette_score(X_scaled, labels, sample_size=10000, random_state=42)
    results.append((k, km.inertia_, sil))
    print(f"k={k}  inertia={km.inertia_:,.0f}  silhouette={sil:.3f}")

# ---- fit final model at k=4 (matches project brief; also a reasonable knee in the curve above) ----
K = 4
kmeans = KMeans(n_clusters=K, random_state=42, n_init=10)
feat["cluster"] = kmeans.fit_predict(X_scaled)

# ---- profile each cluster: mean feature values + churn rate ----
profile = feat.groupby("cluster")[cluster_features + ["churned"]].mean().round(2)
profile["user_count"] = feat.groupby("cluster").size()
profile["pct_of_base"] = (profile["user_count"] / len(feat) * 100).round(1)

print("\n=== Cluster profiles (mean values) ===")
print(profile.to_string())

feat[["user_id", "cluster"] + cluster_features + ["churned"]].to_csv(
    f"{OUT}/payflow_user_segments.csv", index=False
)
print(f"\nSaved segments for {len(feat):,} users -> payflow_user_segments.csv")
