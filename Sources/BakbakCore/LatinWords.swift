/// Words the spelling rules get wrong: common Hindi words with their own usual spelling, and English words that the
/// Hindi pack writes in Devanagari. Add a word as "देवनागरी latin".
let latinWords: [String: String] = {
    var words: [String: String] = [:]
    for list in [hindiWords, englishWords] {
        let parts = list.split(whereSeparator: \.isWhitespace).map(String.init)
        for i in stride(from: 0, to: parts.count - 1, by: 2) {
            words[listKey(parts[i])] = parts[i + 1].replacingOccurrences(of: "_", with: " ")
        }
    }
    return words
}()

private let hindiWords = """
मैं main में mein हूँ hoon हूं hoon हाँ haan हां haan नहीं nahi नही nahi ना na यह yeh वह woh वो wo ये ye और aur
क्या kya क्यों kyun क्यूँ kyun हम hum तुम tum तुम्हें tumhe उन्हें unhe इन्हें inhe हमें hame मुझे mujhe उन्होंने unhone इन्होंने inhone
बहुत bahut कहाँ kahan यहाँ yahan वहाँ wahan जहाँ jahan ठीक theek कुछ kuch अच्छा achha अच्छी achhi अच्छे achhe
गया gaya गई gayi गयी gayi गए gaye नई nayi नए naye कई kai आई aayi आए aaye आया aaya लाई laayi माँ maa चाय chai राय rai गाय gaay
दो do भाई bhai छह chhe छः chhe छोटा chhota पानी paani खाना khana जाना jaana जाने jaane जाता jaata जाती jaati जाते jaate
आप aap अब ab मत mat कृपया kripya धन्यवाद dhanyavaad नमस्ते namaste शुक्रिया shukriya ज़्यादा zyada वक्त waqt वक़्त waqt
दवाई dawai दवा dawa मज़ा maza सही sahi अभी abhi कभी kabhi सभी sabhi तभी tabhi सब sab वगैरह vagairah
बेटा beta पापा papa मम्मी mummy दीदी didi नाना nana दादा dada चाचा chacha हफ्ता hafta हफ्ते hafte महीना mahina महीने mahine
मैंने maine गाँव gaon आईं aayin महंगा mehnga महंगी mehngi महंगे mehnge जन्मदिन janamdin बहन behen
फिर phir फल phal फूल phool फूलों phoolon फेंक phenk फेंको phenko फेंकना phenkna फैल phail फैला phaila फैलना phailna फटा phata फटी phati फट phat
फँस phans फँसा phansa फँसी phansi फूफा phupha फाड़ phaad फोड़ phod फिसल phisal फुलका phulka
पाँच paanch सात saat आठ aath दस das बीस bees तीस tees सौ sau हज़ार hazaar लाख lakh रुपये rupaye रुपए rupaye
"""

private let englishWords = """
प्लीज please मूवी movie मूवीज movies डन done मीटिंग meeting ऑफिस office फोन phone मोबाइल mobile नंबर number मैसेज message मेसेज message
लिंक link शेयर share चेक check प्लान plan टाइम time टाइमिंग timing कॉल call वीडियो video फोटो photo फाइल file फाइलें files फ़ोल्डर folder
ईमेल email इमेल email मेल mail ओके okay थैंक्स thanks थैंक thank यू you सॉरी sorry हेलो hello हैलो hello हाय hi बाय bye
कोड code कोडिंग coding बग bug बग्स bugs टेस्ट test टेस्टिंग testing सर्वर server डेटा data डेटाबेस database एरर error इश्यू issue टीम team मैनेजर manager
क्लाइंट client प्रोजेक्ट project डेडलाइन deadline रिपोर्ट report अपडेट update डाउनलोड download अपलोड upload इंस्टॉल install डिलीट delete सेव save
सेंड send फॉरवर्ड forward ग्रुप group चैट chat ऐप app एप app ऐप्स apps वेबसाइट website इंटरनेट internet नेट net वाईफाई wifi वाइफाइ wifi नेटवर्क network
लैपटॉप laptop कंप्यूटर computer स्क्रीन screen चार्जर charger चार्ज charge बैटरी battery कैमरा camera पासवर्ड password अकाउंट account लॉगिन login
लॉगआउट logout ओटीपी OTP यूपीआई UPI एटीएम ATM पीडीएफ PDF एआई AI यूआई UI एपीआई API आईडी ID टीवी TV एसी AC सीईओ CEO एचआर HR
पेमेंट payment बैंक bank लोन loan ईएमआई EMI बिल bill कैश cash कार्ड card ऑनलाइन online ऑफलाइन offline ऑर्डर order डिलीवरी delivery रिफंड refund
डिस्काउंट discount प्राइस price बजट budget सैलरी salary इन्वॉइस invoice इनवॉइस invoice टैक्स tax शॉपिंग shopping मार्केट market मॉल mall
ट्रेन train फ्लाइट flight टिकट ticket होटल hotel कैब cab टैक्सी taxi ऑटो auto कार car बाइक bike मेट्रो metro स्टेशन station
एयरपोर्ट airport ट्रैफिक traffic पार्किंग parking रोड road पेट्रोल petrol बुक book बुकिंग booking कैंसिल cancel कन्फर्म confirm कंफर्म confirm
डॉक्टर doctor हॉस्पिटल hospital मेडिसिन medicine जिम gym स्कूल school कॉलेज college क्लास class एग्जाम exam एग्ज़ाम exam टीचर teacher
होमवर्क homework पार्टी party बर्थडे birthday गिफ्ट gift वीकेंड weekend हॉलिडे holiday म्यूजिक music गेम game मैच match क्रिकेट cricket सीरीज series
रेस्टोरेंट restaurant कॉफी coffee पिज्जा pizza बर्गर burger केक cake लंच lunch डिनर dinner ब्रेकफास्ट breakfast स्नैक्स snacks फ्रिज fridge
किचन kitchen रूम room बाथरूम bathroom लाइट light फैन fan डोर door सोफा sofa टेबल table बैग bag शर्ट shirt जैकेट jacket
स्टार्ट start स्टॉप stop रीस्टार्ट restart ऑन on ऑफ off ओपन open क्लोज close एड add ऐड add एडिट edit कॉपी copy पेस्ट paste प्रिंट print
सेट set सेटिंग setting सेटिंग्स settings ऑप्शन option बटन button फीचर feature डिजाइन design वर्जन version रिलीज release डिप्लॉय deploy डिबग debug
रिव्यू review अप्रूव approve मर्ज merge पुश push ब्रांच branch बैकएंड backend फ्रंटएंड frontend क्लाउड cloud सॉफ्टवेयर software हार्डवेयर hardware
प्रॉब्लम problem सॉल्यूशन solution आइडिया idea टॉपिक topic पॉइंट point लिस्ट list नोट note नोट्स notes डॉक्यूमेंट document प्रेजेंटेशन presentation
स्लाइड slide शीट sheet एक्सेल excel इंटरव्यू interview जॉब job रिज्यूमे resume कंपनी company बॉस boss कलीग colleague स्टाफ staff लीव leave
बिजी busy फ्री free लेट late रेडी ready श्योर sure फाइनल final इम्पोर्टेंट important इंपोर्टेंट important अर्जेंट urgent सिंपल simple ईजी easy
हार्ड hard फास्ट fast स्लो slow बेस्ट best गुड good बैड bad नाइस nice कूल cool ग्रेट great परफेक्ट perfect न्यू new ओल्ड old स्पेशल special
सीरियस serious टेंशन tension मूड mood लाइफ life फ्रेंड friend फ्रेंड्स friends फैमिली family ब्रो bro सर sir मैडम madam मैम ma'am
वेट wait हेल्प help ट्राई try यूज use चेंज change मिस miss मिक्स mix फिक्स fix सपोर्ट support रिप्लाई reply कमेंट comment लाइक like पोस्ट post
फॉलो follow सब्सक्राइब subscribe चैनल channel व्हाट्सएप WhatsApp वॉट्सऐप WhatsApp व्हाट्सऐप WhatsApp यूट्यूब YouTube गूगल Google इंस्टाग्राम Instagram
फेसबुक Facebook ज़ूम Zoom डिस्कॉर्ड Discord मंडे Monday ट्यूसडे Tuesday वेडनेसडे Wednesday थर्सडे Thursday फ्राइडे Friday सैटरडे Saturday संडे Sunday
टुडे today टुमारो tomorrow मॉर्निंग morning इवनिंग evening नाइट night मिनट minute सेकंड second घंटा ghanta नॉर्मल normal एक्चुअली actually
बेसिकली basically मेबी maybe यस yes नो no बट but सो so ऑलरेडी already एंड and द the फॉर for इंग्लिश English हिंदी Hindi इंडिया India
लोकेशन location एड्रेस address मैप map नोटिफिकेशन notification रिमाइंडर reminder कैलेंडर calendar शेड्यूल schedule ट्रेनिंग training सिस्टम system
प्रोसेस process रिक्वेस्ट request रिस्पॉन्स response कनेक्शन connection कनेक्ट connect ब्लॉक block अलार्म alarm स्पीकर speaker हेडफोन headphone माइक mic
स्वेटर sweater गैस gas अंकल uncle आंटी aunty डाउन down अप up थिएटर theatre पॉपकॉर्न popcorn कीबोर्ड keyboard माउस mouse एंट्री entry हीरो hero
हीरोइन heroine विलेन villain नेटफ्लिक्स Netflix रिचार्ज recharge वायरस virus इंजीनियर engineer लिफ्ट lift प्रोफाइल profile कैंसल cancel
इन्वेस्टमेंट investment इन्वेस्ट invest फीडबैक feedback पेज page ब्राउज़र browser टैब tab डायरेक्टर director क्लाइमेक्स climax रिमोट remote
सिक्योरिटी security गार्ड guard टैबलेट tablet प्रिंटर printer केबल cable यूएसबी USB पेनड्राइव pendrive हार्डडिस्क harddisk मेमोरी memory
स्टोरेज storage बैकअप backup रिस्टोर restore क्रैश crash हैंग hang लोड load लोडिंग loading सर्च search क्लिक click स्क्रॉल scroll स्क्रीनशॉट screenshot
सिग्नल signal हॉटस्पॉट hotspot ब्लूटूथ bluetooth डाटा data यूज़र user यूजर user एडमिन admin लॉग log टोकन token क्वेरी query फंक्शन function क्लास class
वेरिएबल variable लाइब्रेरी library फ्रेमवर्क framework कमिट commit रिपॉजिटरी repository पाइपलाइन pipeline डैशबोर्ड dashboard टिकट ticket
डेमो demo स्प्रिंट sprint क्लाइंट्स clients कस्टमर customer सेल्स sales मार्केटिंग marketing फाइनेंस finance अकाउंटेंट accountant ट्रांसफर transfer
ट्रांजैक्शन transaction क्रेडिट credit डेबिट debit चेकबुक chequebook स्टॉक stock शेयर्स shares प्रॉफिट profit लॉस loss बोनस bonus इंक्रीमेंट increment
एक्सपेंस expense रेंट rent डिपॉजिट deposit इंटरेस्ट interest पॉलिसी policy एग्रीमेंट agreement कॉन्ट्रैक्ट contract साइन sign फॉर्म form
कॉन्फ्रेंस conference प्रेजेंट present एजेंडा agenda टारगेट target परफॉर्मेंस performance एक्सपीरियंस experience स्किल skill स्किल्स skills
टीमलीड team_lead लीडर leader बॉस boss सीनियर senior जूनियर junior इंटर्न intern इंटर्नशिप internship रेजिग्नेशन resignation नोटिस notice
शिफ्ट shift ओवरटाइम overtime ब्रेक break केबिन cabin कैंटीन canteen रिसेप्शन reception विज़िट visit ट्रिप trip टूर tour हॉस्टल hostel फ्लैट flat
अपार्टमेंट apartment बिल्डिंग building सोसाइटी society प्लंबर plumber इलेक्ट्रीशियन electrician मैकेनिक mechanic ड्राइवर driver सर्विस service
एक्टर actor एक्ट्रेस actress फिल्म film फिल्में films ट्रेलर trailer टीज़र teaser सीन scene डायलॉग dialogue कॉमेडी comedy हॉरर horror एक्शन action
रोमांटिक romantic स्टोरी story एंडिंग ending एपिसोड episode सीज़न season सॉन्ग song डांस dance कॉन्सर्ट concert सिनेमा cinema शो show
स्टोर store शॉप shop साइज size कलर color ब्रांड brand ऑफर offer सेल sale कूपन coupon रिटर्न return एक्सचेंज exchange पैकेट packet पार्सल parcel
कूरियर courier क्वालिटी quality रिव्यूज reviews रेटिंग rating ब्लड blood प्रेशर pressure शुगर sugar टेबलेट tablet फीवर fever एक्सरसाइज exercise डाइट diet
वॉक walk योगा yoga रनिंग running हेल्दी healthy साइकिल cycle हाईवे highway टोल toll सर्विसिंग servicing टायर tyre इंजन engine
ब्रेकअप breakup रिलेशनशिप relationship डेट date मैरिज marriage इंगेजमेंट engagement पार्टनर partner बेबी baby किड्स kids गाइड guide
प्रैक्टिस practice रिजल्ट result एडमिशन admission फीस fees सब्जेक्ट subject मैथ्स maths साइंस science कोर्स course ट्यूशन tuition डिग्री degree
स्टूडेंट student प्रोफेसर professor यूनिवर्सिटी university असाइनमेंट assignment नेम name ग्लास glass प्लेट plate बॉटल bottle चॉकलेट chocolate
आइसक्रीम ice_cream जूस juice सैंडविच sandwich नूडल्स noodles चिकन chicken सूप soup सलाद salad मेन्यू menu वेटर waiter टिप tip बुफे buffet
सिचुएशन situation रीजन reason एक्सक्यूज excuse कन्फ्यूजन confusion कन्फ्यूज confuse डिसीजन decision सरप्राइज surprise बोर bore बोरिंग boring
इंटरेस्टिंग interesting अमेजिंग amazing क्रेजी crazy स्मार्ट smart लकी lucky हैप्पी happy सैड sad एंग्री angry टायर्ड tired रिलैक्स relax एन्जॉय enjoy
सेफ safe सीक्रेट secret पर्सनल personal प्राइवेट private पब्लिक public ऑफिशियल official रेगुलर regular एक्स्ट्रा extra टोटल total हाफ half फुल full
डबल double सिंगल single फर्स्ट first सेकंड second लास्ट last नेक्स्ट next करेंट current लेटेस्ट latest अवेलेबल available पॉसिबल possible
मैनेज manage हैंडल handle डिस्कस discuss डिसाइड decide सजेस्ट suggest सजेशन suggestion एक्सप्लेन explain कंप्लीट complete पेंडिंग pending
अटेंड attend जॉइन join जॉइनिंग joining रिजेक्ट reject सिलेक्ट select एक्सेप्ट accept सबमिट submit अप्लाई apply ट्रैक track स्कैन scan
ड्राफ्ट draft सब्जेक्ट subject अटैच attach अटैचमेंट attachment स्पैम spam म्यूट mute अनम्यूट unmute स्टेटस status स्टोरी story रील reel रील्स reels
दिल्ली Delhi मुंबई Mumbai जयपुर Jaipur बैंगलोर Bangalore बेंगलुरु Bengaluru कोलकाता Kolkata चेन्नई Chennai हैदराबाद Hyderabad पुणे Pune
गुड़गांव Gurgaon नोएडा Noida अमेरिका America
रिकॉर्ड record रिकॉर्डिंग recording सब्सक्रिप्शन subscription इंश्योरेंस insurance प्रमोशन promotion अपॉइंटमेंट appointment
"""
