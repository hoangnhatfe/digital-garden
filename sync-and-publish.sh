#!/bin/bash
# Sync from Obsidian vault Public/ to digital-garden content/ and publish

VAULT_PUBLIC="/Users/hoangnhat/Desktop/ObsidianVault/HoangNhatVault/Public"
DG_CONTENT="/Users/hoangnhat/Desktop/digital-garden/content"

echo "🔄 Syncing vault → digital-garden..."
rsync -av --delete "$VAULT_PUBLIC/" "$DG_CONTENT/"

echo ""
echo "📝 Git status:"
cd /Users/hoangnhat/Desktop/digital-garden
git status --short

echo ""
read -p "Commit and push? (y/n) " -n 1 -r
echo ""

if [[ $REPLY =~ ^[Yy]$ ]]; then
    git add -A
    git commit -m "Sync from vault: $(date '+%Y-%m-%d %H:%M')"
    git push origin main
    echo ""
    echo "✅ Published! View at: https://digital-garden-three-hazel.vercel.app"
else
    echo "⏸️  Skipped. Run 'git add -A && git commit && git push' manually."
fi
