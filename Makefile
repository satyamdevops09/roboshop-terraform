help: ## Show this help message
	@echo "Usage: make <target>"
	@echo ""
	@echo "Available targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

dev-init: ## Dev init
	git pull
	rm -rf .terraform/terraform.tfstate
	terraform init -backend-config=./environments/dev/state.tfvars

dev-plan: ## Dev plan
	terraform plan -var-file=./environments/dev/main.tfvars


dev-apply: dev-init ## Dev apply
	terraform apply -target='module.eks["main"].aws_eks_cluster.main' -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token)
	aws eks update-kubeconfig --name dev --region us-east-1
	@for entry in workstation github-runner; do \
		case $$entry in \
			workstation) principal='arn:aws:iam::479363499437:role/workstation-role' ;; \
			github-runner) principal='arn:aws:iam::479363499437:role/github-runner-ec2-role' ;; \
		esac; \
		if aws eks describe-access-entry --cluster-name dev --principal-arn "$$principal" >/dev/null 2>&1; then \
			if ! terraform state list | grep -Fxq "module.eks[\"main\"].aws_eks_access_entry.access[\"$$entry\"]"; then \
				terraform import -var-file=./environments/dev/main.tfvars -var token=$(token) "module.eks[\"main\"].aws_eks_access_entry.access[\"$$entry\"]" "dev:$$principal" || exit 1; \
			fi; \
			policy='arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy'; \
			if aws eks list-associated-access-policies --cluster-name dev --principal-arn "$$principal" --query "associatedAccessPolicies[?policyArn=='$$policy'].policyArn" --output text | grep -q "$$policy"; then \
				if ! terraform state list | grep -Fxq "module.eks[\"main\"].aws_eks_access_policy_association.main[\"$$entry\"]"; then \
					terraform import -var-file=./environments/dev/main.tfvars -var token=$(token) "module.eks[\"main\"].aws_eks_access_policy_association.main[\"$$entry\"]" "dev#$$principal#$$policy" || exit 1; \
				fi; \
			fi; \
		fi; \
	done
	terraform apply -target='module.eks["main"].aws_eks_access_entry.access' -target='module.eks["main"].aws_eks_access_policy_association.main' -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token)
	terraform apply -var-file=./environments/dev/main.tfvars -auto-approve -var token=$(token)

dev-destroy: dev-init ## Dev destroy
	aws eks update-kubeconfig --name dev --region us-east-1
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

tools-infra: ## prod tool infra
	git pull
	cd tools ; terraform init ; terraform apply -auto-approve -var token=$(token)