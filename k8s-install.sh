#!/bin/bash
# k8s-install.sh
# Installs Kubernetes with kubeadm on Ubuntu.
# On the master machine:   bash k8s-install.sh master
# On each worker machine:  bash k8s-install.sh worker

ROLE=$1

if [ "$ROLE" != "master" ] && [ "$ROLE" != "worker" ]
then
    echo "Please run: bash k8s-install.sh master   (or worker)"
    exit 1
fi

echo "Step 1: Turning off swap"
sudo swapoff -a

echo "Step 2: Allowing this machine to forward network traffic"
sudo modprobe br_netfilter
echo "br_netfilter" | sudo tee /etc/modules-load.d/k8s.conf
echo "net.ipv4.ip_forward = 1" | sudo tee /etc/sysctl.d/k8s.conf
sudo sysctl --system

echo "Step 3: Installing containerd, the container runtime"
sudo apt-get update
sudo apt-get install -y containerd
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
sudo systemctl restart containerd

echo "Step 4: Adding the Kubernetes package repository"
sudo apt-get install -y apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.38/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.38/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list

echo "Step 5: Installing kubelet, kubeadm and kubectl"
sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl

if [ "$ROLE" = "master" ]
then
    echo "Step 6: Creating the control plane"
    sudo kubeadm init --pod-network-cidr=10.244.0.0/16

    echo "Step 7: Setting up kubectl for this user"
    mkdir -p $HOME/.kube
    sudo cp /etc/kubernetes/admin.conf $HOME/.kube/config
    sudo chown $(id -u):$(id -g) $HOME/.kube/config

    echo "Step 8: Installing the pod network (Flannel)"
    kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

    echo "Master is ready. Run the command below on each worker, with sudo in front:"
    sudo kubeadm token create --print-join-command
else
    echo "Worker is ready. Now run the kubeadm join command from the master, with sudo in front."
fi
