# k8s-install

A shell script that installs a Kubernetes cluster on Ubuntu using kubeadm.
The same script is run on every machine; one word decides whether the machine
becomes the control plane (master) or a worker node.

## What it builds

- 1 control plane node and 2 worker nodes
- Ubuntu 26.04 LTS on AWS EC2 (t3.small)
- Kubernetes v1.38
- containerd v2.2 as the container runtime
- Flannel as the pod network

## Requirements

- Ubuntu with `apt-get`
- 2 CPUs and 2 GB of memory per machine (kubeadm refuses less on the control plane)
- The machines must be able to reach each other on their private IP addresses
- A user with sudo rights

## How to use it

On the master machine:

    bash k8s-install.sh master

The run ends by printing a `kubeadm join` command.

On each worker machine:

    bash k8s-install.sh worker

Then run the printed `kubeadm join` command on the worker, with `sudo` in front.

Check the cluster from the master:

    kubectl get nodes

## What the script does

Steps 1 to 5 run on every machine:

1. Turns off swap, because the kubelet does not start when swap is on.
2. Loads the `br_netfilter` kernel module and enables IPv4 forwarding, so
   container traffic can be routed between nodes.
3. Installs containerd and sets `SystemdCgroup = true` in
   `/etc/containerd/config.toml`, because the kubelet expects the systemd
   cgroup driver on this machine.
4. Adds the official Kubernetes package repository and its signing key.
5. Installs kubelet, kubeadm and kubectl, and holds them at that version so a
   normal system update cannot upgrade the cluster by accident.

Steps 6 to 8 run on the master only:

6. `kubeadm init` creates the control plane: certificates, the kubeconfig
   files, and the static pod manifests for the API server, etcd, the scheduler
   and the controller manager.
7. Copies `/etc/kubernetes/admin.conf` to `~/.kube/config` so kubectl can
   reach the cluster as this user.
8. Installs Flannel. Until a pod network is installed, the nodes stay
   `NotReady`.

A worker needs nothing beyond steps 1 to 5 and the join command.

## Notes from building this

- The join token is valid for 24 hours. After that, `kubeadm join` keeps
  retrying at the pre-flight stage instead of failing clearly. A new command is
  printed with `sudo kubeadm token create --print-join-command` on the master.
- The `--pod-network-cidr=10.244.0.0/16` value is not optional: it is the range
  Flannel expects.
- Files are written with `echo ... | sudo tee file` and not
  `sudo echo ... > file`, because the redirect is done by the user's own shell
  before sudo starts, which fails with permission denied in `/etc`.
- The control plane components run as containers on the master. After a stop
  and start of the machine the kubelet reads `/etc/kubernetes/manifests` again
  and starts them back up, so the cluster survives a restart.
- Kubernetes talks to containerd directly, so Docker Engine is not installed on
  these nodes.

## Limitations

- Written for a fresh machine; it is not meant to be run twice.
- No error handling: if a step fails the script continues, so the output has to
  be read.
- Flannel does not support NetworkPolicy. A cluster that needs network policies
  would use a different add-on, such as Calico.
