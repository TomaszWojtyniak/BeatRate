//
//  KnownAlbums.swift
//  AccountUseCases
//

/// Albums most people know, offered in the onboarding: many genres and decades, some Polish.
nonisolated public enum KnownAlbums {
    /// Apple Music catalog ids, in the order they are shown, checked in Poland and the US.
    /// Two albums have an id per country; the catalog finds only the one of the user's.
    public static let ids: [String] = [
        "1440783617", // Nirvana, Nevermind
        "1440828886", // Kendrick Lamar, To Pimp a Butterfly
        "1437797156", // Dawid Podsiadło, Małomiasteczkowy
        "269572838", // Michael Jackson, Thriller
        "1450695723", // Billie Eilish, WHEN WE ALL FALL ASLEEP, WHERE DO WE GO?
        "697194953", // Daft Punk, Discovery
        "1065973699", // Pink Floyd, The Dark Side of the Moon
        "1700977640", // Taco Hemingway, Marmur
        "1422677780", // Amy Winehouse, Back to Black
        "1097861387", // Radiohead, OK Computer
        "1538003494", // Dua Lipa, Future Nostalgia
        "1441164426", // The Beatles, Abbey Road
        "1440866782", // Eminem, The Marshall Mathers LP
        "1511556411", // Myslovitz, Miłość w czasach popkultury
        "663097964", // Arctic Monkeys, AM
        "1571968136", // Metallica, Metallica (Poland)
        "1572046434", // Metallica, Metallica (US)
        "1708308989", // Taylor Swift, 1989 (Taylor's Version)
        "1146195596", // Frank Ocean, Blonde
        "594061854", // Fleetwood Mac, Rumours
        "1544001314", // Paktofonika, Kinematografia
        "724466069", // Massive Attack, Mezzanine
        "1499378108", // The Weeknd, After Hours
        "528436018", // Linkin Park, Hybrid Theory
        "268443092", // Miles Davis, Kind of Blue
        "1565300094", // sanah, Irenka
        "1440838039", // Tame Impala, Currents
        "6781023399", // Queen, A Night at the Opera
        "1460473526", // Beyoncé, Lemonade
        "665404621", // Depeche Mode, Violator
        "1098862922", // Kult, Tata Kazika
        "403037872", // Adele, 21 (Poland)
        "1544491232", // Adele, 21 (US)
        "1451901307", // Kanye West, Graduation
        "1039796877", // David Bowie, Ziggy Stardust
        "1122775993", // Coldplay, A Rush of Blood to the Head
        "697064630", // Republika, Nowe sytuacje
        "1276760743", // Lauryn Hill, The Miseducation of Lauryn Hill
        "580708175", // Led Zeppelin, Led Zeppelin IV
        "1440653096", // Portishead, Dummy
        "1746073079", // O.S.T.R., Życie po śmierci
        "1746833068", // Prince, Purple Rain
        "1440782221", // Dr. Dre, 2001
        "693089637", // Maanam, Nocny patrol
        "1538081586", // Marvin Gaye, What's Going On
        "1442652922", // Hey, Fire
    ]
}
