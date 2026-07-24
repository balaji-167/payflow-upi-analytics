"""
PayFlow Churn Model — Logistic Regression
==========================================
Trains a churn classifier on the RFM feature set built in build_features.py.
Evaluated with precision/recall/confusion matrix, not accuracy, because the
12.7% churn base rate makes accuracy a misleading metric (a model that
predicts "nobody churns" would score ~87% accuracy while being useless).
"""
import pandas as pd
import numpy as np
from sklearn.model_selection import train_test_split
from sklearn.linear_model import LogisticRegression
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (
    classification_report, confusion_matrix, roc_auc_score, precision_recall_curve
)

OUT = r"C:\Users\Madhu\Desktop\Balaji Reddy\payflow_capstone"
feat = pd.read_csv(f"{OUT}/payflow_churn_features.csv")

# ---- feature selection ----
numeric_cols = [
    "tenure_days", "frequency_txn_count", "monetary_total", "monetary_avg",
    "recency_days", "failure_rate", "session_count",
    "completed_session_rate", "avg_session_duration",
]
categorical_cols = ["city_tier", "device_os", "acquisition_channel", "kyc_status"]

X = pd.get_dummies(feat[numeric_cols + categorical_cols], columns=categorical_cols, drop_first=True)
y = feat["churned"]

# ---- train/test split (stratified so both sets keep the same 12.7% churn rate) ----
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.2, random_state=42, stratify=y
)

# ---- scale numeric features (logistic regression is sensitive to feature scale) ----
scaler = StandardScaler()
X_train_scaled = scaler.fit_transform(X_train)
X_test_scaled = scaler.transform(X_test)

# ---- train ----
# class_weight='balanced' upweights the minority (churned) class during training,
# since 87/13 imbalance otherwise biases the model toward always predicting "stays"
model = LogisticRegression(max_iter=1000, class_weight="balanced", random_state=42)
model.fit(X_train_scaled, y_train)

# ---- evaluate ----
y_pred = model.predict(X_test_scaled)
y_prob = model.predict_proba(X_test_scaled)[:, 1]

print("=== Confusion Matrix ===")
cm = confusion_matrix(y_test, y_pred)
print(pd.DataFrame(cm, index=["Actual: Stayed", "Actual: Churned"],
                    columns=["Pred: Stayed", "Pred: Churned"]))

print("\n=== Classification Report ===")
print(classification_report(y_test, y_pred, target_names=["Stayed", "Churned"]))

print(f"ROC-AUC: {roc_auc_score(y_test, y_prob):.3f}")

# ---- coefficients: which features actually drive churn ----
coef_df = pd.DataFrame({
    "feature": X.columns,
    "coefficient": model.coef_[0]
}).sort_values("coefficient", key=abs, ascending=False)

print("\n=== Top drivers of churn (standardized coefficients) ===")
print(coef_df.to_string(index=False))

# ---- save scored users (probability of churn per user, for the whole eligible base) ----
X_all_scaled = scaler.transform(X)
feat["churn_probability"] = model.predict_proba(X_all_scaled)[:, 1]
feat[["user_id", "churned", "churn_probability"]].to_csv(
    f"{OUT}/payflow_churn_scores.csv", index=False
)
print(f"\nSaved churn scores for {len(feat):,} users -> payflow_churn_scores.csv")
