# Buyer lead sources

This folder records research into B2B websites that list buyer import requirements, for an India export brokerage.

The machine-readable list is in `sources.csv`. Each row has the site name, region (Global or Europe), status, a short detail, the URL, and the last check date.

## Summary counts

58 sites were checked.

| Group | Count |
| --- | --- |
| A. Listings scraped | 4 |
| B. Blocked automated requests or needs login | 24 |
| C. Opened, but no public buyer requests found | 20 |
| D. Did not load in our test | 10 |

B2BMap is counted in group A. Its CSV status is `scraped_then_blocked`.

## A. Listings scraped (4)

Status: `scraped`, except B2BMap (`scraped_then_blocked`).

- **ExportersIndia** (Global) — https://www.exportersindia.com/buyers/ — working, best source; gave all 15 leads on 22 Dec. Roughly 95% of its requests come from buyers in India. Full buyer contacts need a paid plan.
- **Enterprise Europe Network** (Europe) — https://een.ec.europa.eu/partnering-opportunities?type=BR — working; 16 EU leads in testing. Keep only Business Request profiles.
- **ExportBureau** (Global) — https://www.exportbureau.com/trade_leads.html — worked in the portal's test.
- **B2BMap** (Global) — https://b2bmap.com/buyleads — worked at first, blocked (403) on 22 Dec.

## B. Blocked automated requests or needs login (24)

Status: `blocked`. A site marked blocked refused automated requests or needs a login; it may still open in a normal browser.

### Global (12)

- **Go4WorldBusiness** — https://www.go4worldbusiness.com/
- **TradeWheel** — https://www.tradewheel.com/buyers/
- **EC21** — https://www.ec21.com/buying-leads/
- **ExportHub** — https://www.exporthub.com/buyers/
- **TradeKey** — https://www.tradekey.com/
- **TradeFord** — https://www.tradeford.com/buy-offers/
- **GlobalTradePlaza** — https://www.globaltradeplaza.com/buy-offers.html
- **TradeIndia** — https://www.tradeindia.com/TradeLeads/buy/ — requires JavaScript
- **IndiaMART** — https://dir.indiamart.com/ — rate-limited, 429
- **Tridge** — https://www.tridge.com/ — login and paid tier
- **WorldBid** — https://www.worldbid.com/
- **Kompass** — https://www.kompass.com/ — company directory

### Europe (12)

- **Merkandi** — https://merkandi.com/
- **Orderchamp** — https://www.orderchamp.com/
- **DirectIndustry** — https://www.directindustry.com/
- **AgriExpo** — https://www.agriexpo.online/
- **AgriMP** — https://www.agrimp.com/
- **Oferteo** — https://www.oferteo.pl/zlecenia — homepage opens, requests page blocked
- **Restposten** — https://www.restposten.de/ankaufsgesuche — empty response
- **Sqetch** — https://www.sqetch.co/ — empty response
- **TradeFox** — https://www.tradefox.co/ — empty response
- **Wikifarmer** — https://www.wikifarmer.com/
- **Common Objective** — https://www.commonobjective.co/
- **Xometry** — https://xometry.eu/

## C. Opened, but no public buyer requests found (20)

Status: `no_public_requests`.

### Europe (15)

- **Europages** — https://www.europages.co.uk/
- **WLW Germany** — https://www.wlw.de
- **WLW Austria** — https://www.wlw.at
- **Wer-zu-wem** — https://www.wer-zu-wem.de
- **Ankorstore** — https://www.ankorstore.com/
- **Faire** — https://www.faire.com/
- **Zentrada** — https://www.zentrada.com/
- **Techpilot** — https://www.techpilot.de/ — supplier account needed
- **Manufy** — https://www.manufy.com/
- **Sewport** — https://www.sewport.com/
- **Laserhub** — https://laserhub.com
- **FreshPlaza** — https://www.freshplaza.com — news
- **AgroChart** — https://www.agrochart.com — market data
- **Orderfox** — https://www.orderfox.com — no longer an RFQ board
- **SupplyFinder** — https://www.supplyfinder.com — buy-leads page missing

### Global (5)

- **SelinaWamucii** — https://www.selinawamucii.com/
- **BizVibe** — https://www.bizvibe.com/
- **TradeHolding** — https://www.tradeholding.com/
- **Fibre2Fashion** — https://www.fibre2fashion.com/ — buying-leads page missing
- **eWorldTrade** — https://www.eworldtrade.com/buy-leads/ — nearly empty page

## D. Did not load in our test (10)

Status: `failed_to_load`.

### Global (6)

- **TradeGet** — https://www.tradeget.com/
- **Made-in-India** — https://www.made-in-india.com/
- **IndianExporters** — https://www.indianexporters.com/
- **TradeBoss** — https://www.tradeboss.com/
- **Toboc** — https://www.toboc.com/
- **ECPlaza** — https://www.ecplaza.net/

### Europe (4)

- **Allegro** — https://allegro.pl
- **B2B.eu** — https://www.b2b.eu
- **CentralStock** — https://www.centralstock.com
- **FoodyMarket** — https://www.foodymarket.com

## How the test was done

The test used automated page requests on 20 Dec 2026, plus a routine run on 22 Dec 2026.

A site marked blocked refused automated requests or needs a login; it may still open in a normal browser.

Alibaba and AliExpress, government tenders, and buyers in India, China, Hong Kong and Macau are excluded by choice.

## Terms caveat

Being able to scrape a site does not mean its listings can be resold.

Go4WorldBusiness's terms (https://www.go4worldbusiness.com/terms) prohibit commercial reuse and compiling a database, manually or automatically.

The terms of the four sources in group A have not yet been reviewed.
