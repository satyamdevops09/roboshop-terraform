help: ## Show this help message
	@echo "Usage: make <target>"
	@echo ""
	@echo "Available targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

dev-init: ## Dev init
	rm -rf .terraform/terraform.tfstate
	terraform init -backend-config=./environments/dev/state.tfvars

dev-plan: ## Dev plan
	terraform plan -var-file=./environments/dev/main.tfvars -var token=$(token)


dev-apply: dev-init ## Dev apply
	terraform apply -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token)

dev-destroy: dev-init ## Dev destroy
	aws eks update-kubeconfig --name dev --region us-east-1
	@set -e; \
	terraform apply -refresh-only -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token); \
	state=$$(terraform state list); \
	if printf '%s\n' "$$state" | grep -Fxq 'helm_release.external-secrets'; then \
		terraform apply -target='helm_release.external-secrets' -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token); \
	fi
	terraform destroy -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token)

prod-init: ## prod init
	rm -rf .terraform/terraform.tfstate
	terraform init -backend-config=./environments/prod/state.tfvars

prod-plan: ## prod plan
	terraform plan -var-file=./environments/prod/main.tfvars


prod-apply: prod-init ## prod apply
	terraform apply -var-file=./environments/prod/main.tfvars -auto-approve -var token=$(token)

prod-destroy: prod-init ## prod destroy
	terraform destroy -var-file=./environments/prod/main.tfvars -auto-approve -var token=$(token)
