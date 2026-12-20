.PHONY: bootstrap gateway-api metallb cert-manager

bootstrap: gateway-api metallb cert-manager

gateway-api:
	kubectl apply --server-side -k platform/gateway-api
	kubectl wait --for=condition=Established --timeout=90s \
		crd/gatewayclasses.gateway.networking.k8s.io \
		crd/gateways.gateway.networking.k8s.io \
		crd/httproutes.gateway.networking.k8s.io

metallb:
	kubectl apply -k platform/metallb/upstream
	kubectl rollout status deployment/controller -n metallb-system --timeout=120s
	kubectl rollout status daemonset/speaker -n metallb-system --timeout=120s

cert-manager:
	kubectl apply --server-side -k platform/cert-manager/upstream
	kubectl rollout status deployment/cert-manager -n cert-manager --timeout=120s
	kubectl rollout status deployment/cert-manager-webhook -n cert-manager --timeout=120s
	kubectl rollout status deployment/cert-manager-cainjector -n cert-manager --timeout=120s
