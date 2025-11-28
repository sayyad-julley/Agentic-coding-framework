---
name: shadcn_scaffolder
description: Scaffold ShadCN UI components with verification
---

# ShadCN Scaffolder Skill

## scaffold_shadcn_component
```bash
#!/bin/bash
component=$1
npx shadcn-ui@latest add "$component" --yes
if [ -f "components/ui/$component.tsx" ]; then
  echo "✓ Component $component installed"
else
  echo "✗ Failed to install component $component" >&2
  exit 1
fi
```
