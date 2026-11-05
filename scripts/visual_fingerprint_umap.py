#!/usr/bin/env python3
"""UMAP projection sidecar for Visual Fingerprint service.

Input (stdin): JSON { "features": [[...], [...]], "n_neighbors": int, "random_state": int, "incremental": bool, "existing_embedding": [[x,y],...] | null, "existing_features": [[...],...] | null }
Output (stdout): JSON { "embedding": [[x,y], ...], "method": "umap" }

Falls back to PCA if umap-learn is not installed.
"""
import sys
import json

def main():
    data = json.load(sys.stdin)
    features = data["features"]
    n_neighbors = data.get("n_neighbors", 15)
    random_state = data.get("random_state", 42)
    incremental = data.get("incremental", False)
    existing_embedding = data.get("existing_embedding")
    existing_features = data.get("existing_features")

    if len(features) == 0:
        print(json.dumps({"embedding": [], "method": "empty"}))
        return

    if len(features) == 1:
        print(json.dumps({"embedding": [[0.0, 0.0]], "method": "single"}))
        return

    try:
        import umap
        reducer = umap.UMAP(
            n_components=2,
            n_neighbors=min(n_neighbors, len(features) - 1),
            random_state=random_state,
            metric="euclidean"
        )

        if incremental and existing_embedding and existing_features:
            # Fit on existing, transform new
            existing = existing_features
            new_features = features[len(existing):]
            if len(new_features) == 0:
                embedding = existing_embedding
            else:
                reducer.fit(existing)
                new_emb = reducer.transform(new_features)
                embedding = existing_embedding + new_emb.tolist()
        else:
            embedding = reducer.fit_transform(features).tolist()

        method = "umap"
    except ImportError:
        # Fallback: simple PCA via numpy
        import numpy as np
        X = np.array(features)
        # Center
        X_centered = X - X.mean(axis=0)
        # SVD
        U, S, Vt = np.linalg.svd(X_centered, full_matrices=False)
        embedding = (U[:, :2] * S[:2]).tolist()
        method = "pca_fallback"
    except Exception as e:
        # Last resort: random projection
        import random
        random.seed(random_state)
        embedding = [[random.uniform(-1, 1), random.uniform(-1, 1)] for _ in features]
        method = f"error_fallback: {str(e)}"

    print(json.dumps({"embedding": embedding, "method": method}))

if __name__ == "__main__":
    main()
