module HistoricalEvents::NinthCentury
extend self

def summary
%q(
        In China the Song dynasty was established. The Muslim World experienced a cultural zenith, especially in al-Andalus under the Caliphate of Córdoba and in the Samanid Empire under Ismail Samani. Additionally, there was a cultural flourishing for the Byzantine Empire and the First Bulgarian Empire.
        The Medievalist and historian of technology Lynn White said that 'to the modern eye, it is very nearly the darkest of the Dark Ages ... if it was dark, it was the darkness of the womb'. Similarly, Helen Waddell wrote that the 10th century was that which 'in the textbooks disputes with the seventh the bad eminence, the nadir of the human intellect'
        )
end

def events(yr)
 items =
[
[802,"Jayavarman II of the Khmer people in Cambodia founds the Khmer empire and establishes the Angkorian dynasty."],
[803,"Construction on the Leshan Giant Buddha in Tang Dynasty China is complete, after 90 years of rock-carving on a massive cliff-side."],
[805..820,"Tang Dynasty was under the rule of Emperor Xianzong of Tang."],
[809..815,"War between the Byzantine empire and Bulgaria."],
[811,"Battle of Pliska fought between a Byzantine force led by emperor Nicephorus I and a Bulgarian army commanded by Khan Krum. Byzantines are defeated in a series of engagements, culminating with the death of Nicephorus I."],
[813,"Byzantines are heavily defeated by the Bulgars at Versinikia."],
[813,"China is reunited.[clarification needed]"],
[813..915,"Period of serious Arab naval raids on shores of Tyrrhenian and Adriatic seas."],
[814,"Charlemagne dies in the city of Aachen."],
[815,"A 30-year peace agreement is signed between Bulgaria and the Byzantine Empire."],
[820,"Muḥammad ibn Mūsā al-Khwārizmī writes his treatise on Algebra The Compendious Book on Calculation by Completion and Balancing."],
[824,"Han Yu dies."],
[825,"Battle of Ellandun,King Egbert of Wessex defeats Mercia and establishes the kingdom of Wessex as the supreme Kingdom in England."],
[825,"Borobudur is completed during the reign of Samaratungga.[4]"],
[827..902,"Aghlabids established emirate (province) in Sicily and subsequently raids Southern Italy."],
[830,"The Ghana (Wagadu) Empire is established."],
[830,"The House of Wisdom, a library and translation institute established in Baghdad by al-Ma'mun, Abbasid caliph, to transfer the knowledge of Greeks, Persians, Indians, etc. to the Muslim world. The Compendious Book on Calculation by Completion and Balancing, a book of algebra, is also written there by Al-Khwarizmi."],
[835,"Sweet Dew Incident occurs. Emperor Wenzong of the Tang Dynasty conspires to kill the powerful eunuchs of the Tang court, but the plot is foiled."],
[839..842,"Vlastimir defeats Presian."],
[840,"Death of Louis the Pious."],
[841,"Dublin is founded on the east coast of Ireland by the Vikings."],
[842,"Samaale becomes chief of the Hashiyah clan and launches the conquest of Somalia. This paves the way for Hashiyic colonisation of the Peninsular, displacing the native Cushitic peoples of Somalia"],
[843,"The Carolingian Empire is at its height in territory and area. The three sons of Louis the Pious reach an agreement known as the Treaty of Verdun and split the Carolingian empire into three divisions; East Francia was given to Louis the German, West Francia to Charles the Bald and Middle Francia to Lothair I."],
[844,"The first Viking raid in Iberia"],
[845,"Buddhism is persecuted and banned in China."],
[846..859,"Emperor Xuānzong of Tang reigned. He was considered[by whom?] the last capable emperor of the Tang dynasty."],
[846," 11,000 Saracen Arab squadrons from Africa, with 500 horses, desecrate Christian shrines in Rome, including the tombs and basilicas of Sts. Peter and Paul."],
[848..852,"The west bank of the Tiber is annexed into the city of Rome. A defensive wall, commissioned by Pope Leo IV, is built around what came to be called the Leonine City as a defensive response to the Saracen desecration of Rome in [846."],
[850..875,"The first Norse settlers arrive on Iceland."],
[851,"The Arab merchant Sulaiman al-Tajir visits the Chinese seaport at Guangzhou in southern China, and observes the manufacturing of porcelain, the Islamic mosque built at Guangzhou, the granary system of the city, and how its municipal administration functioned."],
[856,"Prambanan is completed. According to the Shivagrha inscription, Rakai Pikatan — the husband of Pramodhawardhani — defeated Balaputra."],
[859,"Muslims establish the University of Al Karaouine as a madrasa in Fez, Morocco."],
[860,"Balaputra, the maharaja of Suvarnadvipa and the ruler of Srivijaya, constructs the Buddhist temple and monastery in Nalanda India, on the land given by King Devapaladeva. of Pala in Benggala, according to the Nalanda inscription."],
[861,"Assassination of Abbasid caliph al-Mutawakkil (r. [847..861) and decline of the Abbasid Caliphate."],
[862,"The beginning of the Rurik Dynasty in Rus'."],
[863,"The Chinese author Duan Chengshi describes the slave trade, ivory trade, and ambergris trade of Somalia in East Africa."],
[862,"The Bagratuni Dynasty of Medieval Armenia begins with Ashot I."],
[863..879,"Period of schism between Eastern and Western churches."],
[864,"Christianization of Bulgaria under Boris I"],
[867,"Onward revival of the Byzantine Empire under the Macedonian dynasty."],
[868,"Ahmad ibn Tulun breaks away from the Abbasid Caliphate and establishes the independent Tulunid dynasty."],
[869,"An earthquake and tsunami struck Japan's Sanriku coast, killing 1,000 people."],
[870,"Christianization of the Serbs."],
[870,"Prague Castle founded."],
[871..899,"Reign of Alfred the Great, the first king of the English."],
[872,"Iceland settled by Ingolfur Arnarson from Norway."],
[875..884,"Huang Chao leads an unsuccessful rebellion against the Tang Dynasty in China."],
[878,"Battle of Ethandun results in the victory of Alfred the Great over the Danish warlord Guthrum."],
[885,"Arrival of the disciples of Saints Cyril and Methodius, Clement of Ohrid and Naum of Preslav in Bulgaria. Development of the Cyrillic Alphabet."],
[888,"The Carolingian Empire declines and falls after the death of Charles III."],
[893,"Council of Preslav - Vladimir-Rasate is dethroned and succeeded as Prince of Bulgaria by Simeon I; the capital is moved from Pliska to Preslav; the Byzantine clergy is expelled and replaced by Bulgarian; Old Bulgarian becomes the official language of the country."],
[895,"The year of the Magyars arrival in Pannonia. This year is widely accepted as the beginning of the Hungarian 'Landtaking'."],
[898,"King Alfred the Great of Wessex, First King of The English, dies."],
[898,"The oldest text discovered in the Philippines—an acquittance document in Old Javanese—is inscribed on a copperplate in Luzon. The acquittance took place on 21 April 900[10] and involved several aristocrats and high-ranking officials from kingdoms within the islands of Luzon, Mindanao, and Java. The document is currently called the Laguna copperplate inscription."],
[898,"Bulgaria stretches from the mouth of the Danube to Epirus and Bosnia."],
[898,"Pallava dynasty ends in Southern India."],
[898,"To-ji in Kyoto, completed in the late 9th century"],
[898,"Womb World mandala, To-ji, Kyoto, is made. Heian period."],
]
rng = yr if (yr).is_a? Range
rng = (yr..yr) if yr.is_a? Integer
list = items.select{|e| rng.cover? (e.first)}
return list if list.any?
end
end
