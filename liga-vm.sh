#!/bin/bash

usage () {
  cat <<EOF
  Start ou desliga de forma forçada as vm's do server, worker e redis que foram criadas pelo terraform de forma local

  USO:

  $0 ligar        # starta as vm's
  $0 1            # starta as vm's
  $0 0            # desliga as vm's de forma forçada
  $0 desligar     # desliga as vm's de forma forçada
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

VMS=("server" "worker" "redis")
modo="${1:-}"

if [[ "$modo" == 'ligar' || "$modo" == '1' ]]; then

  for VM in "${VMS[@]}"; do
    if command virsh start "ubunutu-cluster-vm-$VM" 2>&1 | grep -q "error: Domain"; then
      echo "A VM ubunutu-cluster-vm-$VM já está rodando normalmente"
    elif ! command virsh list --all 2>/dev/null | grep -q ubunutu-cluster-vm-$VM; then
      virsh start "ubunutu-cluster-vm-$VM"
    fi
  done

elif [[ "$modo" == 'desligar' || "$modo" == '0' ]]; then

  for VM in "${VMS[@]}"; do
    if command virsh destroy "ubunutu-cluster-vm-$VM" 2>&1 | grep -q "error: Failed"; then
      echo "Não foi possível pausar a VM ubunutu-cluster-vm-$VM pois não está rodando"
    elif ! command virsh list --all 2>/dev/null | grep -q ubunutu-cluster-vm-$VM; then
      virsh destroy "ubunutu-cluster-vm-$VM"
    fi
  done

else
  echo "❌ Nenhum parâmetro foi passado para desligar ou ligar as VMs"
fi
