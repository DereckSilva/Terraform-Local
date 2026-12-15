#!/bin/bash

USUARIO=dereck
IPS=("192.168.100.50" "192.168.100.60" "192.168.100.70")

# remove hosts antigos para os ips
for IP in "${IPS[@]}"; do
  ssh-keygen -R "$IP"
done

# atribuindo as chaves para os hosts conhecidos
for IP in "${IPS[@]}"; do
  ssh-keyscan -H "$IP" >> ~/.ssh/known_hosts
done

# realizando a conexão do host com as máquinas
for IP in "${IPS[@]}"; do
  if ssh -o BatchMode=yes "$USUARIO@$IP" 'cloud-init status --wait && hostname'; then
    echo "Conexão com $IP realizada com sucesso"
  else
    echo "Falha na conexão com $IP"
  fi
done
