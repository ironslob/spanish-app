# Review pack: 60 prototype entries

> **Superseded in part (27 November 2026).** The owner has waived review for now and the drafting assistant has since added 540 entries (IDs es-0061 to es-0600; see `content/sources/SOURCES.md` section 7). Gap 1 below is now resolved: `ser`, `estar`, `hacer` and `poder` are in the set. The per-entry sheet covers only the original 60 entries and is kept as the record of the pre-check. Nothing in this file is an approval.

Prepared 27 November 2026 for the Spanish-competent reviewer (ADR 0002). **This is a pre-check by the drafting assistant, not a review.** It flags things to look at. It does not approve anything. Record decisions in `review-log.json` and `CHECKLIST.md`.

## Gaps found in the content before review

1. **Core verbs missing.** `spec/product.md` §7 names `ser`, `estar`, `tener`, `ir` as core verbs that must rank highly. `tener` and `ir` are in; `ser` (candidate pool rank 63) and `estar` (rank 131) are not. `hacer` (rank 68) and `poder` (rank 362) are also absent. The pool's lemma table understates some verbs (see `content/sources/SOURCES.md` §6).
2. **Selection log is incomplete.** M1-T05 requires `selection-log.csv` to record every candidate removed or labelled. The log has only the 60 chosen entries, so skipped candidates such as `ser` aren't recorded.
3. **Register is mixed.** Some entries use formal `usted` forms, others informal `tú`. The reviewer needs to pick a policy. For travel service encounters, formal is usually the better default.
4. **Stem-changing verbs.** The example sentences use conjugated forms (`quiero`, `puede`), but the card shows only the infinitive. This is expected under the spec (no conjugation exercises), but it's worth knowing when judging examples.

## Per-entry sheet

Columns: **Pre-check** is my flag. **Reviewer verdict** and **Notes** are blank for the reviewer to fill in. Checklist numbers refer to `CHECKLIST.md`.

| ID | Band | Rank | Spanish | English | Example (ES / EN) | Pre-check | Reviewer verdict | Notes |
|---|---|---|---|---|---|---|---|---|
| es-0001 | 1 | 1 | querer | to want (also: to love (someone)) | Quiero una mesa para dos, por favor. / I'd like a table for two, please. | Alternative "to love (someone)" is a different sense; move to a separate entry or drop it (checklist 1, 4). | ☐ approve ☐ change ☐ retire | |
| es-0002 | 1 | 2 | ir | to go (also: to get to) | ¿Cómo voy al aeropuerto? / How do I get to the airport? | "How do I get to the airport?" is a looser fit for "to go"; check the primary meaning (checklist 3). | ☐ approve ☐ change ☐ retire | |
| es-0003 | 1 | 3 | tener | to have | ¿Tiene una habitación libre? / Do you have a free room? | — | ☐ approve ☐ change ☐ retire | |
| es-0004 | 1 | 4 | necesitar | to need | Necesito ayuda, por favor. / I need help, please. | — | ☐ approve ☐ change ☐ retire | |
| es-0005 | 1 | 5 | pagar | to pay (also: to pay for) | ¿Puedo pagar con tarjeta? / Can I pay by card? | — | ☐ approve ☐ change ☐ retire | |
| es-0006 | 1 | 6 | comer | to eat (also: to have lunch) | Quiero comer algo ligero. / I'd like to eat something light. | — | ☐ approve ☐ change ☐ retire | |
| es-0007 | 1 | 7 | beber | to drink (also: to have a drink) | ¿Qué quieres beber? / What would you like to drink? | Informal "tú" here; register policy needed (see pack notes). | ☐ approve ☐ change ☐ retire | |
| es-0008 | 1 | 8 | hablar | to speak (also: to talk) | ¿Habla inglés? / Do you speak English? | — | ☐ approve ☐ change ☐ retire | |
| es-0009 | 1 | 9 | entender | to understand | No entiendo. ¿Puede repetirlo? / I don't understand. Can you repeat it? | Formal "¿Puede repetirlo?" next to informal entries elsewhere; register policy needed. | ☐ approve ☐ change ☐ retire | |
| es-0010 | 1 | 10 | pedir | to ask for (also: to order, to request) | Voy a pedir una cerveza. / I'm going to order a beer. | "to ask for" and es-0030 "to ask" both gloss as "ask"; check they stay distinct in the front. | ☐ approve ☐ change ☐ retire | |
| es-0011 | 1 | 11 | el agua | water | Un vaso de agua, por favor. / A glass of water, please. | — | ☐ approve ☐ change ☐ retire | |
| es-0012 | 1 | 12 | el baño | toilet (also: bathroom) | ¿Dónde está el baño? / Where is the toilet? | — | ☐ approve ☐ change ☐ retire | |
| es-0013 | 1 | 13 | la cuenta — *en un restaurante* | bill | La cuenta, por favor. / The bill, please. | — | ☐ approve ☐ change ☐ retire | |
| es-0014 | 1 | 14 | el hotel | hotel | ¿Hay un hotel cerca de aquí? / Is there a hotel near here? | — | ☐ approve ☐ change ☐ retire | |
| es-0015 | 1 | 15 | la habitación | room (also: bedroom) | Quisiera una habitación doble. / I'd like a double room. | — | ☐ approve ☐ change ☐ retire | |
| es-0016 | 1 | 16 | la ayuda | help | Gracias por tu ayuda. / Thank you for your help. | — | ☐ approve ☐ change ☐ retire | |
| es-0017 | 1 | 17 | la comida | food (also: meal) | La comida aquí es excelente. / The food here is excellent. | "comida" also means the midday meal in Spain; add a sense note or a regional note if it matters (checklist 4, 5). | ☐ approve ☐ change ☐ retire | |
| es-0018 | 1 | 18 | el dinero | money | No tengo dinero en efectivo. / I don't have any cash. | — | ☐ approve ☐ change ☐ retire | |
| es-0019 | 1 | 19 | la mesa | table | ¿Tienen una mesa libre? / Do you have a free table? | — | ☐ approve ☐ change ☐ retire | |
| es-0020 | 1 | 20 | el billete — *para el tren o el avión* | ticket | Quiero un billete para Madrid. / I'd like a ticket to Madrid. | English "ticket" is shared with es-0060; frontContext disambiguates, check it is enough. | ☐ approve ☐ change ☐ retire | |
| es-0021 | 2 | 1 | llegar | to arrive (also: to get there) | ¿A qué hora llega el tren? / What time does the train arrive? | — | ☐ approve ☐ change ☐ retire | |
| es-0022 | 2 | 2 | salir | to leave (also: to depart, to go out) | El autobús sale a las ocho. / The bus leaves at eight. | — | ☐ approve ☐ change ☐ retire | |
| es-0023 | 2 | 3 | comprar | to buy | Quiero comprar un mapa de la ciudad. / I'd like to buy a map of the city. | — | ☐ approve ☐ change ☐ retire | |
| es-0024 | 2 | 4 | reservar | to book (also: to reserve) | Quisiera reservar una mesa para esta noche. / I'd like to book a table for tonight. | — | ☐ approve ☐ change ☐ retire | |
| es-0025 | 2 | 5 | buscar | to look for (also: to search for) | Busco la estación de tren. / I'm looking for the train station. | — | ☐ approve ☐ change ☐ retire | |
| es-0026 | 2 | 6 | esperar | to wait for (also: to wait) | Espero el autobús en la parada. / I'm waiting for the bus at the stop. | — | ☐ approve ☐ change ☐ retire | |
| es-0027 | 2 | 7 | volver | to come back (also: to return, to go back) | Volvemos al hotel a las diez. / We're going back to the hotel at ten. | Primary "to come back" does not match the example "We're going back to the hotel"; consider "to go back" or "to return" (checklist 1). | ☐ approve ☐ change ☐ retire | |
| es-0028 | 2 | 8 | encontrar | to find | No encuentro mi llave. / I can't find my key. | — | ☐ approve ☐ change ☐ retire | |
| es-0029 | 2 | 9 | cambiar | to change (also: to exchange) | ¿Dónde puedo cambiar dinero? / Where can I change money? | — | ☐ approve ☐ change ☐ retire | |
| es-0030 | 2 | 10 | preguntar | to ask (also: to ask a question) | Voy a preguntar en recepción. / I'm going to ask at reception. | "to ask" overlaps es-0010 "to ask for"; check the distinction (checklist 4). | ☐ approve ☐ change ☐ retire | |
| es-0031 | 2 | 11 | el aeropuerto | airport | El aeropuerto está lejos del centro. / The airport is far from the centre. | — | ☐ approve ☐ change ☐ retire | |
| es-0032 | 2 | 12 | el tren | train | El tren sale del andén dos. / The train leaves from platform two. | — | ☐ approve ☐ change ☐ retire | |
| es-0033 | 2 | 13 | el autobús | bus | ¿Dónde puedo tomar el autobús al centro? / Where can I get the bus to the centre? | — | ☐ approve ☐ change ☐ retire | |
| es-0034 | 2 | 14 | la calle | street (also: road) | Mi hotel está en esta calle. / My hotel is on this street. | — | ☐ approve ☐ change ☐ retire | |
| es-0035 | 2 | 15 | la tienda | shop (also: store) | Hay una tienda en la esquina. / There is a shop on the corner. | — | ☐ approve ☐ change ☐ retire | |
| es-0036 | 2 | 16 | el restaurante | restaurant | Conozco un buen restaurante cerca. / I know a good restaurant nearby. | — | ☐ approve ☐ change ☐ retire | |
| es-0037 | 2 | 17 | el precio | price | ¿Cuál es el precio de la habitación? / What is the price of the room? | — | ☐ approve ☐ change ☐ retire | |
| es-0038 | 2 | 18 | la maleta | suitcase | Mi maleta es azul. / My suitcase is blue. | — | ☐ approve ☐ change ☐ retire | |
| es-0039 | 2 | 19 | la llave | key (also: room key) | Perdí la llave de la habitación. / I lost my room key. | — | ☐ approve ☐ change ☐ retire | |
| es-0040 | 2 | 20 | el mapa | map | ¿Tiene un mapa de la ciudad? / Do you have a map of the city? | — | ☐ approve ☐ change ☐ retire | |
| es-0041 | 3 | 1 | perder | to lose (also: to miss (a train or flight)) | Perdí mi teléfono en el taxi. / I lost my phone in the taxi. | — | ☐ approve ☐ change ☐ retire | |
| es-0042 | 3 | 2 | abrir | to open | ¿A qué hora abre el museo? / What time does the museum open? | — | ☐ approve ☐ change ☐ retire | |
| es-0043 | 3 | 3 | cerrar | to close (also: to shut) | La tienda cierra a las nueve. / The shop closes at nine. | — | ☐ approve ☐ change ☐ retire | |
| es-0044 | 3 | 4 | llamar | to call (also: to phone) | ¿Puede llamar a un taxi, por favor? / Can you call a taxi, please? | — | ☐ approve ☐ change ☐ retire | |
| es-0045 | 3 | 5 | enviar | to send | Voy a enviar una postal. / I'm going to send a postcard. | — | ☐ approve ☐ change ☐ retire | |
| es-0046 | 3 | 6 | alquilar | to rent (also: to hire) | Quiero alquilar una bicicleta. / I'd like to hire a bicycle. | — | ☐ approve ☐ change ☐ retire | |
| es-0047 | 3 | 7 | mostrar | to show | ¿Me puede mostrar el menú? / Can you show me the menu? | — | ☐ approve ☐ change ☐ retire | |
| es-0048 | 3 | 8 | seguir | to continue (also: to keep going, to follow) | Siga recto hasta el semáforo. / Keep going straight on to the traffic lights. | Primary "to continue" but the example means "keep going straight"; check the sense (checklist 1). The example is a formal imperative "Siga", not the infinitive. | ☐ approve ☐ change ☐ retire | |
| es-0049 | 3 | 9 | cruzar | to cross | Cruce la calle y gire a la derecha. / Cross the street and turn right. | Example is a formal imperative ("Cruce ... gire"), which is hard for A1–A2 learners; consider a simpler sentence (checklist 3). | ☐ approve ☐ change ☐ retire | |
| es-0050 | 3 | 10 | recoger | to pick up (also: to collect) | Voy a recoger las maletas. / I'm going to collect the suitcases. | Primary "to pick up" but the example says "collect"; align them (checklist 1). | ☐ approve ☐ change ☐ retire | |
| es-0051 | 3 | 11 | el pasaporte | passport | Aquí tiene mi pasaporte. / Here is my passport. | — | ☐ approve ☐ change ☐ retire | |
| es-0052 | 3 | 12 | el equipaje | luggage (also: baggage) | Mi equipaje no ha llegado. / My luggage hasn't arrived. | — | ☐ approve ☐ change ☐ retire | |
| es-0053 | 3 | 13 | la estación — *de tren o de autobús* | station | ¿Cómo llego a la estación? / How do I get to the station? | Multi-word display with a frontContext; check the Spanish-only context wording. | ☐ approve ☐ change ☐ retire | |
| es-0054 | 3 | 14 | la puerta | door (also: gate (at an airport)) | La puerta del hotel está cerrada. / The hotel door is closed. | — | ☐ approve ☐ change ☐ retire | |
| es-0055 | 3 | 15 | la farmacia | pharmacy (also: chemist's) | ¿Hay una farmacia cerca? / Is there a pharmacy nearby? | — | ☐ approve ☐ change ☐ retire | |
| es-0056 | 3 | 16 | el médico | doctor | Necesito un médico. / I need a doctor. | — | ☐ approve ☐ change ☐ retire | |
| es-0057 | 3 | 17 | la propina | tip (also: gratuity) | ¿Se deja propina aquí? / Do you leave a tip here? | — | ☐ approve ☐ change ☐ retire | |
| es-0058 | 3 | 18 | el cajero automático | cash machine (also: ATM, cashpoint) | Necesito un cajero automático. / I need a cash machine. | Display form "el cajero automático" but the example uses "un cajero automático"; fine, but check the article convention. | ☐ approve ☐ change ☐ retire | |
| es-0059 | 3 | 19 | la tarjeta | card (also: credit card) | ¿Aceptan tarjeta? / Do you take cards? | — | ☐ approve ☐ change ☐ retire | |
| es-0060 | 3 | 20 | la entrada — *para un museo o un concierto* | ticket (also: admission) | Dos entradas para el museo, por favor. / Two tickets for the museum, please. | English "ticket" is shared with es-0020; frontContext disambiguates. | ☐ approve ☐ change ☐ retire | |

## Missing from the set (for the reviewer to decide)

- `ser`, `estar`: core verbs the spec names. Adding them means replacing entries, which needs new IDs under the known-ID policy (ADR 0008) and a manifest update.
- `hacer`, `poder`: high-frequency verbs that any conversation needs.
- Once those are decided, the 60-entry sample should be checked again against the pool's top 120 by rank.
