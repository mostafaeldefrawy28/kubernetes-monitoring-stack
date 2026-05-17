#!/usr/bin/env bash
set -euo pipefail

minikube start --cpus=4 --memory=8192 --driver=docker
minikube addons enable ingress
minikube addons enable metrics-server

kubectl cluster-info
echo "Minikube environment is ready."
