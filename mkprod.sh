#!/bin/bash
# Production : site/ + _redirects + _headers -> branche "production" du dépôt -> Sevalla (lovelydayevent.fr)
set -e
S=/tmp/claude-0/-home-user/20887b6f-fabe-5ce1-a4a5-fdc0d980e6c3/scratchpad
P=$S/prodrepo
MSG="$1"
TODAY=$(date -u +%F)
# Dates de parution programmées (SCHEDULE dans build.py) encore à venir
DATES=$(python3 - <<'PY'
import re,datetime
s=open("/tmp/claude-0/-home-user/20887b6f-fabe-5ce1-a4a5-fdc0d980e6c3/scratchpad/build.py").read()
blk=s[s.index("SCHEDULE = {"):s.index("}",s.index("SCHEDULE = {"))]
t=datetime.date.today().isoformat()
print(" ".join(sorted({d for d in re.findall(r'"(\d{4}-\d\d-\d\d)"',blk) if d>t})))
PY
)
prep() {
cd $S && PUBLISH_DATE=$1 python3 build.py site > /dev/null
rm -rf $S/prod && cp -r $S/site $S/prod && rm -f $S/prod/.htaccess
python3 -I $S/rename_imgs.py $S/prod
printf 'google-site-verification: googlefcf2685566146d48.html' > $S/prod/googlefcf2685566146d48.html
cat > $S/prod/_redirects <<'R'
# www -> domaine principal
https://www.lovelydayevent.fr/*        https://lovelydayevent.fr/:splat          301!
# Anciennes adresses du site WordPress
/agence/                                /agence-evenementielle/                   301
/organisation-de-mariage                /prestations/#organisation                301
/decoration-de-mariage                  /prestations/#design                      301
/coordination-le-jour-du-mariage        /prestations/#coordination                301
/en/agence-organisation-mariage-gironde /en/                                      301
/feed                                   /les-idees-de-lovely-day-inspirations/    301
/comments/feed                          /les-idees-de-lovely-day-inspirations/    301
/wp-admin                               /                                         301
/wp-admin/*                             /                                         301
/location-de-decoration-de-mariage      /prestations/                             301
/en/location-de-decoration-de-mariage   /en/services/                          301
/delphine-ludovic                       /weddingbook-exemples-de-mariages/         301
/en/delphine-ludovic                    /en/weddings/      301
/emilie-aurelien                        /weddingbook-exemples-de-mariages/         301
/en/emilie-aurelien                     /en/weddings/      301
/melissa-sebastien-boheme-mariafe       /weddingbook-exemples-de-mariages/         301
/en/melissa-sebastien-boheme-mariafe    /en/weddings/      301
/mai-rufus                              /weddingbook-exemples-de-mariages/         301
/en/mai-rufus                           /en/weddings/      301
/marie-martin                           /weddingbook-exemples-de-mariages/         301
/anna-raphael                           /weddingbook-exemples-de-mariages/         301
/christelleedouard                      /weddingbook-exemples-de-mariages/         301
/en/marie-martin                        /en/weddings/      301
/weddingbook-exemples-de-mariages/page/* /weddingbook-exemples-de-mariages/        301
/wp-content/*                           /                                         301
/wp-json/*                              /                                         301
/wp-includes/*                          /                                         301
R
cat $S/en_redirects.txt >> $S/prod/_redirects
cat >> $S/prod/_redirects <<'R'
# Restes de WordPress (étiquettes, catégories, flux, pagination)
/tag/*                                  /les-idees-de-lovely-day-inspirations/    301
/category/*                             /les-idees-de-lovely-day-inspirations/    301
/page/*                                 /les-idees-de-lovely-day-inspirations/    301
/author/*                               /agence-evenementielle/                   301
/en/tag/*                               /en/journal/                              301
/en/category/*                          /en/journal/                              301
/:slug/feed/                            /:slug/                                   301
/:slug/feed                             /:slug/                                   301
# Page introuvable
/*                                      /index.html                               404
R
cp $S/llms.txt $S/prod/llms.txt
cat > $S/prod/_headers <<'H'
/*
  Strict-Transport-Security: max-age=31536000
  X-Content-Type-Options: nosniff
  X-Frame-Options: SAMEORIGIN
  Referrer-Policy: strict-origin-when-cross-origin
  Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=(), usb=()
  Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; media-src 'self'; frame-src https://www.youtube-nocookie.com; connect-src 'self' https://formsubmit.co; form-action 'self' mailto:; base-uri 'self'; object-src 'none'; frame-ancestors 'self'; upgrade-insecure-requests
/img/*
  Cache-Control: public, max-age=31536000
/assets/fonts/*
  Cache-Control: public, max-age=31536000
/assets/*
  Cache-Control: public, max-age=86400
H
}
commit() {
cd $P && find . -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} + && cp -r $S/prod/. ./
git add -A && git commit -qm "$1

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_013Na2xn24ndN6rfzWREi6KN" || true
}
if [ ! -d $P/.git ]; then git clone -q --no-checkout /home/user/lovelyday-demo $P; cd $P; git remote set-url origin "$(git -C /home/user/lovelyday-demo remote get-url origin)"; git checkout -q --orphan production; fi
cd $P && git checkout -q production
# 1) version du jour -> branche production (mise en ligne)
prep $TODAY && commit "$MSG"
# 2) versions futures -> branches parution-AAAA-MM-JJ, chacune construite sur la précédente.
#    Le workflow GitHub « parution » avance production sur la bonne branche le jour venu.
git -C $P branch -f prochaine production
for D in $DATES; do
  cd $P && git checkout -q prochaine
  prep $D && commit "Parution programmée du $D"
  git -C $P branch -f parution-$D prochaine
done
cd $P && git checkout -q production
git push -u origin production 2>&1 | tail -1
for D in $DATES; do git push -fq origin parution-$D; done
# branches de parution déjà passées : supprimées du dépôt
for B in $(git ls-remote --heads origin 'parution-*' | sed 's#.*refs/heads/##'); do
  case " $DATES " in *" ${B#parution-} "*) ;; *) git push -q origin --delete $B;; esac
done
# site/ revient à l'état du jour
cd $S && python3 build.py site > /dev/null
echo "Parutions programmées : $DATES"
