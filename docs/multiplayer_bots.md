# Boti v multiplayeru

AI, pohyb, zásahy, munice, léčení, granáty, miny, odměny a náhodné dropy běží na serveru. Klientské instance `oBot` mají `network_visual_only = true`; jejich Step nepokračuje do AI ani do původní death logiky. Begin Step, End Step a rozhodovací alarmy také neřídí klientskou kopii.

## Přenášené informace

| Informace | Přenos |
| --- | --- |
| Vznik, jméno, team, věk, výška, váha, rank, maximální HP/stamina | `BOT_SYNC`, skupina IDENTITY |
| Obě zbraně, jejich attachmenty, vesta, helma, štít, defuse kit | GEAR při změně |
| HP, stamina, zbývající durability vybavení | VITALS při změně; HIT navíc obsahuje výsledné HP |
| Zásobník a rezervní munice obou zbraní | INVENTORY při změně |
| Počty granátů, min, lékárniček | SUPPLIES při změně |
| Killy, smrti, asistence, peníze | STATS při změně |
| Viditelný stav, aktivní slot, reload, healing, flash, vytažený granát/mina, equip, planting | ACTION při změně; časovače si klient posouvá mezi aktualizacemi |
| Pozice a natočení | MOTION ve stávajícím 20Hz serverovém cyklu, pouze při změně, jinak obnovení jednou za sekundu |
| Cíl attachmentu laser | Jen u botů, kteří laser skutečně mají |
| Smrt / odstranění | REMOVE; bez klientských dropů nebo nových zásahů |

Varianta postavy vychází deterministicky z teamu a síťového ID. Postoj a textura zbraně používají společnou `bot_update_texture()`. Dýchání, nohy, krev, nábojnice, kouř a další kosmetické partikly zůstávají lokální. Cíle AI, chasing časovače, náhodné volby pohybu ani seznamy částic se nepřenášejí.

Jeden nový typ paketu `BOT_SYNC` rozlišuje stav, pohyb, odstranění, seznam botů, žádost o stav a příkaz botovi. Datové skupiny se porovnávají při serverové aktualizaci. Úplný stav a seznam živých botů se obnovují jednou za 2 sekundy kvůli ztraceným UDP paketům. Sekvence se kontrolují zvlášť pro jednotlivé skupiny a pro pohyb, takže opožděná výbava nezablokuje novější HP nebo obráceně. Seznam botů opraví i ztracené REMOVE. Neznámé ID vyžádá úplné snapshoty, nejvýše jednou za sekundu.

Pohyb se dávkuje nejvýše po 48 botech. Největší dávka s laserovými cíli má 823 bajtů před síťovými hlavičkami. Náboje a zásoby mají oddělené skupiny, aby se při každém výstřelu neposílaly počty všech granátů a min.

Hráči mají ID 0–255, boti ID od 256. Stávající PROJECTILE_SPAWN, HIT, PLAYER_DEATH a GRENADE_SYNC používají pro útočníka odpovídající širší pole. Kulomet přenáší širší ID operátora. Všichni účastníci tedy musejí používat stejnou verzi hry.

Střely dál používají PROJECTILE_SPAWN, dropy OBJECT_SYNC a granáty GRENADE_SYNC. Evidence střel používá dvojici střelec + ID střely, takže stejné náhodné ID od různých střelců nekoliduje. Do GRENADE_SYNC přibyly akce pro položené miny a serverem potvrzené raketové/sekundární výbuchy. Shrapnely výbuchu neodesílají další PROJECTILE_SPAWN za každý úlomek; zásahy řeší server, klient dostane výbuch a potvrzené HIT efekty. Aktuální miny/granáty se posílají také při připojení klienta. Jejich stav a seznam aktivních ID se obnovují po 5 sekundách, aby po ztraceném paketu nezůstaly klientovi osiřelé miny nebo granáty.

## Kontrola

Statická kontrola typů a pořadí paketových polí:

```text
python tools/check_bot_network.py
```

Tato kontrola nespouští ani nekompiluje GameMaker. Následující scénáře je nutné projít ve dvou instancích hry:

1. Host vytvoří několik botů existující funkcí `spawn_bots(global.MapID)`, případně použije `oBot` umístěné v síťové roomce. Klient se připojí až poté. Porovnat pozice, team, podobu, obě zbraně, attachmenty a všechny položky `oBotTab`.
2. Host i klient střílejí do bota. Zásah se započítá jednou; sledují se HP, durability, hitmarker, krev a odměna za kill. Ověřit i bot–hráč a bot–bot.
3. Nechat bota vystřílet zásobník a přepnout zbraň, včetně brokovnice. Porovnat reload bar, pozici rukou, zvuk a munici. Při nízkém HP ověřit healing bar, spotřebu lékárničky a zvýšení HP.
4. Vyvolat granát, molotov a položení miny. Zabít jejich majitele před dopadem/výbuchem. Ověřit správný zásah, jméno útočníka, jediný výbuch a odstranění miny. Připojit dalšího klienta při aktivní mině/molotovu.
5. Ověřit Javelin, blue laser, botův kulomet a příkaz přátelskému botovi. Klient nesmí lokálně měnit výsledek příkazu ani spouštět AI.
6. Zabít bota s otevřeným `oBotTab`. Okno se zavře, objeví se mrtvola a dropy právě jednou; jeho zbraň, nohy, hitboxy a světla nezůstanou osiřelé.
7. Se ztrátou/zpožděním UDP paketů ověřit doplnění chybějícího spawnu, obnovení výbavy a odstranění mrtvého bota pravidelným seznamem. Starý snapshot nesmí oživit odstraněné ID.
8. Odehrát stejný boj v singleplayeru. Původní AI a spawnovací funkce zůstávají aktivní, síťové pakety se nevytvářejí.

Automaticky se nevytváří nový seznam botů pro další multiplayerové kolo; spouštějí je existující zdroje spawnu a roomové instance. Vlna 5–7 policistů po úspěšném položení bomby už běží také na serveru a replikuje se klientům.
