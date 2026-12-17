# Ssh to etcd pod
kubectl exec -it etcd-prod-mindset-control-plane -n kube-system -- sh

# Ubuntu control plane node: install the etcd client if not present
sudo apt-get install -y etcd-client

# Stop control plane
mv /etc/kubernetes/manifests/*.yaml /tmp/

# Backup
ETCDCTL_API=3 etcdctl snapshot save etcd-backup.db \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key

# Verify
ETCDCTL_API=3 etcdctl snapshot status etcd-backup.db -w table

# Restore to a fresh directory
ETCDCTL_API=3 etcdctl snapshot restore etcd-backup.db --data-dir=/var/lib/etcd-restored

edit etcd.yaml   hostPath  -> /var/lib/etcd-restored
mv /tmp/*.yaml /etc/kubernetes/manifests/    

# Confirm etcd health (from inside or on the node)
ETCDCTL_API=3 etcdctl endpoint health \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key