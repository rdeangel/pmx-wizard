# Credits

## Bash prompt

The bash prompt installed into VMs by the `makers-favourite` cloud-init templates
(`lib/cloudinit.sh`) is adapted from
[minimal-terminal-prompt](https://github.com/Lissy93/minimal-terminal-prompt) by
[Lissy93](https://github.com/Lissy93), licensed under the
[MIT License](https://github.com/Lissy93/minimal-terminal-prompt/blob/main/LICENSE).

Adaptations: colors condensed into shell variables, git segment inlined, and the
block is embedded in cloud-init `user-data` YAML rather than shipped as a
standalone `.bashrc` snippet.

## Tooling

Built and tested with open-source tooling including [Proxmox VE](https://www.proxmox.com),
[cloud-init](https://cloud-init.io), and [dialog](https://invisible-island.net/dialog/).
