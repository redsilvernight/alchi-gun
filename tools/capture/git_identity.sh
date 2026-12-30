# A sourcer : reprend l'identite du dernier commit de main, sans toucher a la configuration Git.
export GIT_AUTHOR_NAME=$(git log -1 --format=%an main) GIT_AUTHOR_EMAIL=$(git log -1 --format=%ae main)
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
