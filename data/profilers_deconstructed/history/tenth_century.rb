module HistoricalEvents::TenthCentury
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
            [907,"Zhu Quanzhong deposes Emperor Ai of Tang and establishes a new Later Liang dynasty."],
            [907,"Sumbing volcano erupts, according to Rukam inscription."],
            [907,"King Balitung creates the Mantyasih inscription containing the list of Mataram kings, moves the capital from Mamratipura to Poh Pitu, and expands Prambanan temple."],
            [910,"Parantaka I of the Chola Dynasty drives out the Pandyan from southern India into Lanka (now Sri Lanka), which he also eventually conquers."],
            [914,"The Warmadewa dynasty rules Bali."],
            [919," the first use of gunpowder in battle occurs with the Chinese Battle of Langshan Jiang (Wolf Mountain River), where the Wuyue naval fleet under Qian Yuanguan defeats the Wu fleet. Qian had used flamethrowers ignited by gunpowder fuses to burn the Wu fleet."],
            [928,"Ziyarid dynasty is established in northern Iran."],
            [928,"During the reign of King Wawa, the capital of Mataram Kingdom in Kewu Plain is devastated, probably by the massive eruption of Mount Merapi."],
            [929,"Mpu Sindok moves the seat of power of the Mataram Kingdom from Kewu Plain in Central Java to Tamwlang in East Java and establishes Isyana Dynasty. The shift is probably as a result of the eruption of Mount Merapi and/or invasion from Srivijaya."],
            [936,"Goryeo Dynasty unifies Later Three Kingdoms of Korea."],
            [937,"Mpu Sindok moves the capital again from Tamwlang to Watugaluh, both near bank of Brantas River in modern Jombang in East Java."],
            [960,"Zhao Kuangyin establishes Song dynasty."],
            [960,"Seljuks convert to Islam."],
            [965,"Khazar kingdom is attacked and defeated by Kievan Rus."],
            [971,"Song Dynasty recorded the ancient sovereign state of Ma-i on the list of states conducting trade in the south seas and the government's efforts to regulate and tax this 'luxurious' trade."],
            [975,"Ghaznavids dynasty, as the first Turk Sultanate, was established in Central Asia."],
            [979,"Song dynasty reunites China."],
            [980,"Dynastic marriage between princess Mahendradatta of Javanese Isyanas and king Udayana of Balinese Warmadewas."],
            [990,"King Dharmawangsa of Medang kingdom launches a naval invasion on Palembang in an unsuccessful attempt to conquer Srivijaya. (to [1006)"],
            [990,"Airlangga, son of King Udayana and Queen Mahendradatta was born in Bali."],
            [996,"Dharmawangsa commissioned the translation of the Mahabharata into Old Javanese."],
            [999,"Samanid dynasty was defeated and conquered by Ghaznavids."],
            [907,"Loire Vikings overrun Brittany; Breton court flees to the England of Edward the Elder."],
            [911,"The Viking Rollo granted County of Rouen by France, official foundation of Normandy."],
            [927," official recognition of the first independent national Church in Europe, the Bulgarian Patriarchate."],
            [927,"Kingdom of England becomes a unified state."],
            [936,"Gorm the Old becomes the first recognized king of Denmark, and thus the Danish Monarchy is founded."],
            [936,"Alan II, with support from Æthelstan, commences the reconquest of Brittany."],
            [955,"The Battle of Lechfeld (10 August 955) sees a decisive victory for Otto I the Great, King of the Germans, over the Hungarian harka Bulcsú and the chieftains Lél (Lehel) and Súr."],
            [966,"Mieszko I, first duke of Poland, baptised a Christian."],
            [968,"Battle of Silistra between Russians and Bulgars."],
            [985..986,"The Norseman Erik the Red begins the colonisation of Greenland."],
            [925,"The medieval Croatian state becomes a unified kingdom under King Tomislav"],
            [988,"Vladimir I, Prince of Kievan Rus', baptised a Christian"],
            [1000,"Establishment of the Eastern Settlement and Western Settlement in Greenland."],
        ]
        rng = yr if (yr).is_a? Range
        rng = (yr..yr) if yr.is_a? Integer
        list = items.select{|e| rng.cover? (e.first)}
        return list if list.any?
    end
end
