################
##### SERVICE ##
#################
# Get name for ELB from nginx-controller  k8s-ingressn-ingressn-ca266c18de-e07b0c34172fb759.elb.eu-south-2.amazonaws.com
kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath="{.status.loadBalancer.ingress[*].hostname}"

##################
#### SECRETS #####
##################
# Get ArgoCD default admin password YJVbYEOHLEqbcsBT
kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath="{.data.password}" | base64 --decode; echo ""
# Get Grafana default admin password SUg5mIx3wgIOtC9wplA3T6Ol6nw4RjtS
kubectl get secret kube-prometheus-stack-grafana -n monitoring -o jsonpath="{.data.admin-password}" | base64 --decode; echo ""
# Kibana y1KgknxFhLDxxBH1TTWOfGYn
kubectl get secret elasticsearch-es-elastic-user -n logging -o jsonpath="{.data.elastic}" | base64 --decode
# Replace secret definition to apply for instance eks secret KMS encrypt on already created cluster with already secrets on it.
kubectl get secrets --all-namespaces -o json | kubectl replace -f -

##################
#### DESCRIBE #####
##################
kubectl describe node <node-name> | grep -E "DiskPressure|Taints|Evicted|ephemeral-storage" -A 2


##################
#### TAINT ####
##################
# node.kubernetes.io/out-of-service with either NoExecute or NoSchedule effect to a Node marking it out-of-service.
# If a Node is marked out-of-service with this taint, the pods on the node will be forcefully deleted if there are no matching tolerations on it and volume detach operations for the pods terminating on the node will happen immediately.
kubectl taint nodes <nodo-caido> node.kubernetes.io/out-of-service=NoExecute:NoExecute
kubectl taint nodes gpu-node-1 dedicated=gpu:NoSchedule-



############
## APPLY ###
############
# For ArgoCD Appproject creation, envsubst template before apply
export APP_NAME="rabbitmq-tester" && envsubst < template.yaml | kubectl apply -f -

#################
## PATCH/EDIT ###
#################
# For quick fix production env
kubectl edit statefulset rabbitmq
kubectl patch deployment metrics-server -n kube-system --type='json' -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}]'
kubectl patch svc -n ktslab webapp --type=json -p='[{"op":"replace","path":"/spec/selector","value":{"app":"web-frontend"}}]'
# Remove PVC finalizers when PVC gets stuch on Terminating
kubectl patch pvc <pvc-name> -n <ns> -p '{"metadata":{"finalizers":null}}' --type=merge
kubectl patch statefulset rabbitmq --type='json' -p='[
  {
    "op": "replace",
    "path": "/spec/template/spec/containers/0/resources/limits/memory",
    "value": "4Gi"
  },
  {
    "op": "replace",
    "path": "/spec/template/spec/containers/0/resources/requests/memory",
    "value": "2Gi"
  }
]'


#####################
### CREATE/EXPOSE ####
#####################
kubectl create deploy my-app --image=nginx --replicas=3 -n exam-lab
kubectl create cm speed-config --from-literal=loglevel=debug -n speed-test
kubectl expose deploy my-app --port=80 --target-port=80 --type=NodePort -n exam-lab


#####################
### PORT FORWARD ####
#####################
# Ingress port-forward: no le pasas un objeto Ingress ni un ConfigMap ni un Secret.
# acceder a un servicio detrás de un Ingress en local, haces port-forward al Service del Ingress Controller (svc/ingress-nginx-controller) o al Service de destino directamente

# Service forward
kubectl port-forward svc/kube-prometheus-stack-prometheus -n monitoring 9090:9090
# Pod forward, Others deploy/<nombre-deploy>, replicaset/<nombre-rs> statefulset/<nombre-sts>
kubectl -n <namespace> port-forward pod/<nombre-pod> 8080:80

###############
#### EXEC #####
###############
# Execute in node via ssm
ssm send-command   --region eu-south-2   --instance-ids $NODE_ID   --document-name "AWS-RunShellScript"   --parameters 'commands=["nc -zv -w 3 10.0.142.186 5432"]'

# Execute in container
kubectl exec -i deployment/db-connectivity-tester -n dev -c <nombre-del-contenedor> -- nslookup name
kubectl exec -i deployment/db-connectivity-tester -n dev -- traceroute -n -m 5 database.cf4acwm6m1ht.eu-south-2.rds.amazonaws.com
kubectl exec -i deployment/db-connectivity-tester -n db-connectivity-tester -- nc -zv -w 3 database.cf4acwm6m1ht.eu-south-2.rds.amazonaws.com 5432
# Open shell in container via pod instance name
kubectl exec -it db-connectivity-tester-7d49b846f4-x9z2p -c my-app-container -n dev -- /bin/sh
# Print injected variables
kubectl exec -it db-connectivity-tester-6f6b464dbb-vblpk -n db-connectivity-tester -- printenv | grep -E "host|username|password"
kubectl exec -i deployment/kube-prometheus-stack-grafana -n monitoring -c grafana -- wget -qO- http://kube-prometheus-stack-alertmanager.monitoring.svc:9093/-/ready
kubectl exec -it daemonset/aws-node-termination-handler -n kube-system -- wget -qO- http://localhost:9092/metrics | grep aws_node_termination_handler
# Profile the container's memory
kubectl exec -n ktslab <pod> -- cat /proc/1/status | grep -i vmsize
kubectl exec -n ktslab <pod> -- cat /proc/meminfo | head

######################
### ROLLING UPDATE ###
######################
# Rolling update
kubectl apply -f archivo.yaml
# Rolling restart and status
kubectl rollout restart daemonset aws-node -n kube-system
kubectl rollout restart statefulset argocd-application-controller -n argocd
kubectl rollout undo deployment/web             # revert to previous revision
kubectl rollout undo deployment/web --to-revision=3
kubectl rollout history deployment/web          # see history
kubectl rollout status deployment/web           # watch rollout progress
kubectl rollout status deployment -n argocd -l app.kubernetes.io/part-of=argocd
kubectl rollout status daemonset/aws-node -n kube-system
kubectl rollout pause deployment/web            # pause (useful for canary-by-hand)
kubectl rollout resume deployment/web
# Argo Rollouts (No deployments)
kubectl argo rollouts restart <nombre-rollout> -n <namespace>

# get servicio
kubectl get svc -n monitoring | grep alertmanager
kubectl get deployment karpenter -n kube-system -o yaml

###########
## SCALE ##
###########
# Scale a replica set named 'foo' to 3
kubectl scale --replicas=3 rs/foo
# Scale a resource identified by type and name specified in "foo.yaml" to 3
kubectl scale --replicas=3 -f foo.yaml
# If the deployment named mysql's current size is 2, scale mysql to 3
kubectl scale --current-replicas=2 --replicas=3 deployment/mysql
# Scale multiple replication controllers
kubectl scale --replicas=5 rc/example1 rc/example2 rc/example3
# Scale stateful set named 'web' to 3
kubectl scale --replicas=3 statefulset/web


#######################
#### SET ENV VARS #####
#######################
kubectl set env daemonset/aws-node -n kube-system ANNOTATE_POD_IP=true
kubectl set env daemonset/aws-node -n kube-system ANNOTATE_POD_IP-
kubectl set env daemonset/aws-node -n kube-system --list
# increase EIP by node (delegación de prefijos en la CNI)
kubectl set env daemonset aws-node -n kube-system ENABLE_PREFIX_DELEGATION=true
kubectl set image deployment/api api=nginx:1.27 -n ktslab

# Set in helm app
helm upgrade <NOMBRE_RELEASE> <RUTA_O_NOMBRE_CHART> -n <NAMESPACE> --reuse-values --set env.MI_VARIABLE_DEBUG=true

##########
### TOP ##
##########
kubectl top pod <nombre-del-pod> -n <namespace> --containers
kubectl top pod <nombre-del-nodo>


##############
#### LOGS ####
##############
# Container logs by pod label match
kubectl logs -n kube-system -l k8s-app=aws-node -c aws-node --tail=50 | grep -E -i "error|ipam|eni|assign"
# Logs by pod instance name
kubectl logs db-connectivity-tester-bd7d5fcc5-4w8f8 -n db-connectivity-tester -c web-validator
kubectl logs -n kube-system -l app.kubernetes.io/name=karpenter --all-containers=true
# Logs of container using Deployment
kubectl logs deployment/argocd-server -n argocd -c argo-rollouts-extension
# Log of previous container instance in pod
kubectl logs ztunnel-zdrfc -n istio-system -c istio-proxy --previous


##############
#### DEBUG ####
##############

kubectl debug node/minikube -it --image=busybox
# chroot /host df -h
# chroot /host free -m
# chroot /host ps aux --sort=-%mem | head
#Comprueba las reglas iptables dentro del network namespace del pod afectado, si aparecen cadenas ISTIO_OUTPUT / ISTIO_PRERT, existen reglas de redirección
kubectl debug <pod-afectado> -n <ns> -it --image=docker.io/istio/base --profile=netadmin -- iptables-save | grep -i istio
# Run ephemeral container in pod for debugging purproses
kubectl debug -it ephemeral-demo --image=busybox:1.28 --target=ephemeral-demo
# Create an interactive debugging session for the pod in the file pod.yaml and immediately attach to it.
# (requires the EphemeralContainers feature to be enabled in the cluster)
kubectl debug -f pod.yaml -it --image=busybox
# Create a debug container named debugger using a custom automated debugging image.
kubectl debug --image=myproj/debug-tools -c debugger mypod
# Create a copy of mypod adding a debug container and attach to it
kubectl debug mypod -it --image=busybox --copy-to=my-debugger
# Create a copy of mypod changing the command of mycontainer
kubectl debug mypod -it --copy-to=my-debugger --container=mycontainer -- sh
# Create a copy of mypod changing all container images to busybox
kubectl debug mypod --copy-to=my-debugger --set-image=*=busybox
# Create a copy of mypod adding a debug container and changing container images
kubectl debug mypod -it --copy-to=my-debugger --image=debian --set-image=app=app:debug,sidecar=sidecar:debug



#############
#### CRD ####
#############
kubectl get crd rollouts.argoproj.io
kubectl get crd -l app.kubernetes.io/name=gateway-api
kubectl api-resources | grep virtualservice

##################
#### GET ####
##################
# Pod debugging get status termination of containers
kubectl get pod <pod-name> --template '{{.status.initContainerStatuses}}'
kubectl get pod <nombre-del-pod> -n <namespace> -o jsonpath='{.status.containerStatuses[*].terminated}'
kubectl get pod <nombre-del-pod> -n <namespace> -o jsonpath='{range .status.containerStatuses[*]}{.name}: reason={.lastState.terminated.reason} exitCode={.lastState.terminated.exitCode} msg={.lastState.terminated.message}{"\n"}{end}'
kubectl get pods -n <namespace> -o=custom-columns=NAME:.metadata.name,STATUS:.status.phase,REASON:.status.containerStatuses[*].state.terminated.reason,EXIT_CODE:.status.containerStatuses[*].state.terminated.exitCode
# Get container from pod
kubectl get pod -n kube-system -l k8s-app=aws-node -o jsonpath='{.items[*].spec.containers[*].name}'
kubectl get pod -n argocd -l app.kubernetes.io/name=argocd-server -o jsonpath='{.items[*].spec.initContainers[*].name}'
# Get pods on specific node
kubectl get pods --field-selector spec.nodeName=<NODE_NAME> --all-namespaces
# Get specific pod containers names
kubectl get pod  aws-node-nzshf -n kube-system -o jsonpath='{.spec.containers[*].name}'
# get argo apps
kubectl get applications.argoproj.io -A # Get Argo applications in all namespaces
#Comprueba la causa de terminación del Pod (OOMKilled vs Evicted & QoS
kubectl get pods -A -o custom-columns='NS:.metadata.namespace,POD:.metadata.name,PHASE:.status.phase,REASON:.status.reason,QOS:.status.qosClass'
# get node pods
kubectl get pods -A -o wide --field-selector spec.nodeName=node
# Get pods with container statuses
kubectl get pods -n <namespace> -o=custom-columns=NAME:.metadata.name,STATUS:.status.phase,REASON:.status.containerStatuses[*].state.terminated.reason,EXIT_CODE:.status.containerStatuses[*].state.terminated.exitCode
kubectl get daemonset aws-node -n kube-system -o jsonpath='{.spec.template.spec.containers[?(@.name=="aws-node")].env[?(@.name=="ENABLE_PREFIX_DELEGATION")].value}'




kubectl get endpointslices -n <namespace> -l kubernetes.io/service-name=<nombre-del-servicio> -o wide

# EVENTS
# Get pod/node events
kubectl get events -n <namespace> --field-selector involvedObject.name=<nombre-del-pod/nombre-nodo> --sort-by=.lastTimestamp
# Get all node events
kubectl get events --field-selector involvedObject.kind=Node --sort-by=.lastTimestamp
# namespace events
kubectl get events -n istio-system --sort-by='.metadata.creationTimestamp'
# all node eviction events
kubectl get events --all-namespaces | grep -i evicted

# API
# Control plane API health validation in case of API connectivity issues/latency
kubectl get --raw='/readyz?verbose'
kubectl get --raw='/livez?verbose'
kubectl get --raw='/healthz'
kubectl cluster-info dump

# PV/PVC
# Ver las restricciones de topología / nodeAffinity del PV
kubectl get pv "$PV_NAME" -o jsonpath='{.spec.nodeAffinity}'
# Ver pvc finalizers when stuck on terminating
kubectl get pvc <pvc> -n <namespace> -o jsonpath='{.metadata.finalizers}'

# NODES
# Get nodes table with karpenter pool/ASG group info
kubectl get nodes -o custom-columns=NAME:.metadata.name,POOL:.metadata.labels."karpenter\.sh/nodepool",CAPACITY:.metadata.labels."karpenter\.sh/capacity-type",MANAGED-BY:.metadata.labels."eks\.amazonaws\.com/nodegroup"
kubectl get nodes -o custom-columns=NAME:.metadata.name,POOL:.metadata.labels."karpenter\.sh/nodepool",MANAGED-BY:.metadata.labels."eks\.amazonaws\.com/nodegroup"
kubectl get nodes -o custom-columns=NAME:.metadata.name,MAX-PODS:.status.allocatable.pods
kubectl get node <nombre-del-nodo> -o jsonpath='{.status.capacity.pods}'
kubectl get nodes -L topology.kubernetes.io/zone,kubernetes.io/hostname

# Get all namespace resources
kubectl api-resources --namespaced=true --verbs=list -o name | xargs -n 1 kubectl -n messaging get --ignore-not-found
kubectl -n <ns> get all,pvc,cm,secret

# Get ns finalizers
kubectl get ns <nombre-ns> -o jsonpath='{.metadata.finalizers}{"\n"}{.status.conditions}'


############
### WAIT ###
############
# bloquea la ejecución de la terminal o del script hasta que uno o varios recursos de Kubernetes alcanzan una condición o estado concreto, o hasta que se cumple el tiempo de espera (--timeout)
kubectl wait node/ip-10-0-1-50.ec2.internal --for=condition=Ready --timeout=90s
kubectl wait node --selector=karpenter.sh/nodepool=low-cost-pool --for=delete --timeout=300s
kubectl wait job/migracion-db --for=condition=Complete --timeout=300s
kubectl wait --for=condition=available deployment/app -n app-data --timeout=5m

############
### RUN ###
############
kubectl run netshoot --rm -it --image=nicolaka/netshoot -- nc -zv <onprem-ip> <port>
# run an interactive busybox Pod with ready shell
kubectl run -it --rm --restart=Never busybox --image=registry.k8s.io/busybox:1.27.2 sh
kubectl  run tmp-test -n <ns> --image=busybox:1.36 --rm -it --restart=Never -- nslookup kubernetes.default

############
### EXPOSE ###
############
# Create service for deployment
kubectl expose deployment hostnames --port=80 --target-port=9376

###################
###### HPA ########
###################
# Option 1
# To scale to 0 first delete HPAs temporarily
kubectl delete hpa --all -n monitoring
# now scale Deployments to 0
kubectl scale deployment --all --replicas=0 -n monitoring

# Option2 via helm so hpa does not need to be deleted
helm upgrade <RELEASE_NAME> <CHART_NAME> -n monitoring --set replicaCount=0 --set autoscaling.enabled=false

################################
###### NODE MAINTENANCE ########
################################
kubectl cordon <node name> # set node on maintenance no pods will be scheduled
kubectl drain <node name>
kubectl drain <node name> --ignore-daemonsets --delete-emptydir-data
kubectl uncordon <node name>

############
#### AUTH/TOKENS ##
############
kubectl auth can-i list deployments --as=system:serviceaccount:argocd:argocd-application-controller -n default
kubectl auth can-i create networkpolicy   --as=system:serviceaccount:argocd:argocd-application-controller   --as-group=argocd:business-operators  -n default
kubectl auth can-i create serviceaccounts/token -n istio-system
kubectl create token <NOMBRE_SERVICE_ACCOUNT> [-n <NAMESPACE>]

############################
# OTHER DEBUGGING COMMANDS #
############################

# Inspeccion uso disco nodo
df -h
df -i # inodes inspection as this can cause also disk pressure
# See the mounting point for a specific directory
df -h /var/lib/kubelet/pods
# logs
du -xh --max-depth=2 /var/log/pods /var/log/containers 2>/dev/null | sort -h | tail -n 20
# emptydir volumnes
du -xh --max-depth=3 /var/lib/kubelet/pods 2>/dev/null | sort -h | tail -n 20
# imagenes
du -xh --max-depth=2 /var/lib/containerd 2>/dev/null | sort -h | tail -n 20
crictl rmi --prune

# Inspeccion cgroups del Pod en el nodo (cgroup v2):
POD_UID=$(kubectl get pod <POD_NAME> -n <NAMESPACE> -o jsonpath='{.metadata.uid}')
kubectl debug node/<NODE_NAME> -it --image=ubuntu:24.04 -- chroot /host bash
ls -la /sys/fs/cgroup/kubepods.slice
find /sys/fs/cgroup -name "*${POD_UID//_/-}*" -o -path "*pod${POD_UID}*" 2>/dev/null

# Revisa memory.max y memory.current en el cgroup del Pod y en el de un contenedor:
POD_CGROUP=$(find /sys/fs/cgroup -type d -name "*pod${POD_UID}*" | head -n 1)
cat "$POD_CGROUP/memory.max" "$POD_CGROUP/memory.current"




# Update local .kube
aws eks update-kubeconfig --region eu-south-2 --name dev-aws-cluster
kubectl config set-context --current --namespace=kube-system
kubectl config use-context kind-dev-cluster

#############
#### AWS ####
#############

#### AWS SECRETS #####
aws secretsmanager get-secret-value --secret-id "dev/grafana/admin-password" --query SecretString --output text
# get secret  ubJAW8xSFH4YiSGKxFt6z0yTFmb9lF0x
aws secretsmanager get-secret-value --secret-id dev/grafana/admin-password --query SecretString --output text --region eu-south-2
# Force deletion of secret, otherwise is scheduled for deletion up to 30 days, can cause problem if you re-run your infraestrucutre after destroy
aws secretsmanager delete-secret   --secret-id dev/grafana/admin-password   --force-delete-without-recovery   --region eu-south-2




#### RDS
aws rds describe-db-instances --region eu-south-2 --query "DBInstances[*].[DBInstanceIdentifier, DBInstanceStatus, Endpoint.Address]" --output table

#### EC2
aws ec2 describe-network-acls --region eu-south-2 --filters "Name=vpc-id,Values=vpc-0665404faa4df3d1" --query "NetworkAcls[*].Entries" --output json
aws ec2 describe-instances --region eu-south-2 --filters "Name=tag:kubernetes.io/cluster/dev-aws-cluster,Values=owned,shared" "Name=instance-state-name,Values=running" --query "Reservations[0].Instances[0].InstanceId" --output text

aws ec2 describe-instances \
    --filters "Name=tag:karpenter.sh/nodepool,Values=low-cost-pool-infra" \
    --query "Reservations[*].Instances[*].{InstanceId:InstanceId, Type:InstanceType, State:State.Name, PrivateIP:PrivateIpAddress, AZ:Placement.AvailabilityZone, LaunchTime:LaunchTime}" \
    --output table

#### SUBNETS
aws ec2 describe-subnets --query "Subnets[*].[SubnetId,CidrBlock,AvailableIpAddressCount]" --output table
aws ec2 describe-subnets \
  --region eu-south-2 \
  --filters "Name=vpc-id,Values=vpc-XXXXXXXXXXXXXXXXX" \
  --query "Subnets[*].[SubnetId, CidrBlock, AvailabilityZone, AvailableIpAddressCount, MapPublicIpOnLaunch]" \
  --output table


# ECR
# login registry for helm publishing
aws ecr get-login-password --region <region> | helm registry login --username AWS --password-stdin <tu-id>.dkr.ecr.<region>.amazonaws.com


#### ASG
# AWS Auto Scaling Groups (ASGs) Not scaling check
aws autoscaling describe-scaling-activities --region eu-south-2 --max-items 5 --query "Activities[*].[StartTime,StatusCode,StatusMessage]" --output table

#### EKS
aws eks update-addon --cluster-name dev-aws-cluster --addon-name vpc-cni --resolve-conflicts OVERWRITE --region eu-south-2
aws eks list-associated-access-policies --cluster-name dev-aws-cluster --principal-arn arn:aws:iam::555968473487:role/dev-argocd-deployer-role

#### IAM
aws iam list-attached-role-policies --role-name dev-eks-nodes-role --region eu-south-2

# AWS Shutdown spot instance
aws ec2 describe-instances \
    --instance-ids <i-xxxxxxxxx> \
    --query "Reservations[].Instances[].SpotInstanceRequestId" \
    --output text
aws ec2 cancel-spot-instance-requests --spot-instance-request-ids sir-it8fj1xg
aws ec2 terminate-instances --instance-ids i-0354899c2882c95ea


# AWS Create Registry and push Images/HelmCharts
aws ecr create-repository \
    --repository-name db-tester \
    --image-scanning-configuration scanOnPush=true \
    --image-tag-mutability MUTABLE
aws ecr get-login-password --region eu-south-2 | docker login --username AWS --password-stdin 555968473487.dkr.ecr.eu-south-2.amazonaws.com
aws ecr get-login-password --region eu-south-2 | helm registry login --username AWS --password-stdin 555968473487.dkr.ecr.eu-south-2.amazonaws.com
podman build -t db-tester .
podman tag db-tester:latest 555968473487.dkr.ecr.eu-south-2.amazonaws.com/aws-registry/db-tester:latest
podman push 555968473487.dkr.ecr.eu-south-2.amazonaws.com/aws-registry/db-tester:latest

################
#### ARGOCD ####
################
argocd app diff my-app
argocd app get my-app --refresh
# Check why a resource is unhealthy
argocd app resources my-app --output json | jq '.[] | select(.health.status != "Healthy")'
# disbale auto sync so the value change persist and is not detected by argo until you sync manually
argocd app set <APP_NAME> --sync-policy manual


#############
#### HELM ###
#############

# 1. GESTIÓN DE REPOSITORIOS
# ------------------------------------------------------------------------------
helm repo add <nombre-repo> <URL-repo>                  # Agregar un repositorio remoto
helm repo update                                        # Actualizar el catálogo local de charts
helm repo list                                          # Listar repositorios configurados
helm search repo <palabra-clave>                        # Buscar un chart en repositorios locales
helm repo remove <nombre-repo>                          # Eliminar un repositorio


# 2. INSPECCIÓN Y RENDERIZADO (DEBUG / GITOPS)
helm get values <nombre-release> -n <namespace>         # Ver el values.yaml aplicado en un release
helm get manifest <nombre-release> -n <namespace>       # Ver los manifiestos YAML de una release activa
helm get notes <nombre-release> -n <namespace>          # Ver notas e instrucciones posinstalación
helm install <release> <repo>/<chart> -f values.yaml --dry-run --debug -n <namespace> # Simular instalación sin aplicar
helm template mi-release ./mi-chart -f values.yaml | kubectl apply -f - # Apply kubectl file with a values file using Helm

# 3. INSTALACIÓN Y DESPLIEGUE
helm install <release> <repo>/<chart> -n <namespace> --create-namespace                # Instalar creando namespace
helm install <release> <repo>/<chart> -f values.yaml -n <namespace>                    # Instalar con archivo de valores
helm install <release> <repo>/<chart> --set key=value,key2=value2 -n <namespace>       # Sobrescribir variables por CLI
helm get manifest karpenter-crd -n kube-system | kubectl apply -f -

# 4. ACTUALIZACIÓN Y MANTENIMIENTO (UPGRADES)
helm upgrade <release> <repo>/<chart> -f values.yaml -n <namespace>                    # Actualizar release existente
helm upgrade --install <release> <repo>/<chart> -f values.yaml -n <namespace> --create-namespace # (instala o actualiza)
helm upgrade --install karpenter-crd oci://public.ecr.aws/karpenter/karpenter-crd --version 1.0.6 -n kube-system --force
# Rollback automático si falla
helm upgrade <release> <repo>/<chart> -f values.yaml -n <namespace> --atomic  --timeout 3m
helm upgrade <RELEASE_NAME> <CHART_NAME> -n monitoring --set replicaCount=0 --set autoscaling.enabled=false

# 5. CONSULTAS E HISTORIAL
helm list -n <namespace>                               # Listar releases en un namespace especifico
helm list -A                                           # Listar releases en TODOS los namespaces
helm history <nombre-release> -n <namespace>           # Ver el historial de revisiones de una release

# 6. ROLLBACK Y RECUPERACIÓN ANTE FALLOS
helm rollback <nombre-release> <numero-revision> -n <namespace> # Volver a una versión previa (ej: revisión 2)

# 7. DESINSTALACIÓN Y LIMPIEZA
helm uninstall <nombre-release> -n <namespace>          # Eliminar release y sus recursos en Kubernetes
helm uninstall <nombre-release> --keep-history -n <namespace> # Eliminar manteniendo historial para auditoría

helm lint

# DEBUG
# worker node see kubelet command and arguments
ps auxw | grep kubelet
iptables-save | grep hostnames
sudo iptables-save -t nat | grep -E "KUBE-|<nombre-del-servicio>"
journalctl -u systemd-logind -u kubelet -n 100 --no-pager
