.PHONY: bootstrap cert-manager

bootstrap: cert-manager

cert-manager:
	kubectl apply --server-side -k platform/cert-manager/upstream
	kubectl rollout status deployment/cert-manager -n cert-manager --timeout=120s
	kubectl rollout status deployment/cert-manager-webhook -n cert-manager --timeout=120s
	kubectl rollout status deployment/cert-manager-cainjector -n cert-manager --timeout=120s
