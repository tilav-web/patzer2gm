import '../openings/opening_lessons.dart';
import '../openings/opening_text.dart';

const openingRulesEn = <OpeningRule, RuleText>{
  OpeningRule.centre: (
    title: 'Take the centre',
    text:
        "Start with e4 or d4. Pawns in the centre leave the opponent's pieces "
        'less room and open the way for your bishop and queen.',
  ),
  OpeningRule.develop: (
    title: 'Bring out knights and bishops',
    text:
        'A piece on its starting square does not fight. Bring out the knights '
        'and bishops towards the centre first, a new piece on every move.',
  ),
  OpeningRule.castle: (
    title: 'Castle early',
    text:
        'Castling moves the king to a safe corner and brings the rook into '
        'play. Usually do it within the first 10 moves.',
  ),
  OpeningRule.queenLater: (
    title: 'Keep the queen back at first',
    text:
        'Here the white queen went to h5 and then f3. Black chased it and got '
        'a knight and a pawn to useful squares. The queen is precious, so any '
        'piece can chase it.',
  ),
  OpeningRule.oneMove: (
    title: 'Do not keep moving one piece',
    text:
        'The black knight moved twice and was traded on d4. Now Black has no '
        'pieces out at all, while White has a bishop out and has castled.',
  ),
  OpeningRule.safety: (
    title: 'Check before every move',
    text:
        'What is the opponent attacking? Here the white queen and bishop aim '
        'at f7: if Black does not notice, the next move is Qxf7 checkmate.',
  ),
};

const openingTextsEn = <OpeningLesson, OpeningText>{
  OpeningLesson.italian: OpeningText(
    name: 'Italian Game',
    why:
        'The best first opening for a beginner: every move follows the basic '
        'rules. The pieces come out fast, the king hides early, and the '
        "bishop aims at f7, the opponent's weakest point.",
    moves: [
      'Takes the centre and opens the way for the queen and the f1 bishop.',
      'The opponent takes a share of the centre too.',
      'The knight comes out and attacks the e5 pawn at once.',
      'The opponent defends the pawn with a knight and brings out a piece.',
      'The bishop aims at f7. Only the king guards it, so it is the weakest '
          "point in the opponent's camp.",
      'The opponent does the same: their bishop aims at your f2.',
      'Prepares d4 later, to build strong pawns in the centre.',
      'The opponent brings out a knight and attacks the e4 pawn.',
      'Defends e4 and opens the way for the c1 bishop. Unhurried but solid.',
      'The opponent supports their centre as well.',
      'The king is safe and the rook joins the game.',
      'The opponent has castled too. Now the real game begins.',
    ],
    plan:
        'Bring out the other pieces with Re1 and Nbd2. When you are ready, '
        'open the centre with d4.',
    careful:
        'The knight on f3 guards your king, so think before moving it away. '
        'Do not attack f7 alone before your pieces are out.',
  ),
  OpeningLesson.spanish: OpeningText(
    name: 'Spanish Opening (Ruy Lopez)',
    why:
        'One of the most famous openings, played by world champions. White '
        'does not strike at once: they put pressure on the knight that '
        'defends e5 and build an advantage step by step.',
    moves: [
      'Takes the centre and opens the way for the queen and bishop.',
      'The opponent puts a pawn in the centre too.',
      'The knight comes out and attacks e5.',
      'The opponent defends e5 with a knight.',
      'The bishop presses the knight that guards e5. Without its defender '
          'the pawn becomes weak.',
      'The opponent asks the bishop: will you take or leave?',
      'The bishop steps back but keeps the pressure on the knight.',
      'The opponent brings out a knight and attacks e4.',
      'King safety first. Even if e4 is taken, White can win the pawn back '
          'with the help of the rook.',
      'The opponent brings out a bishop and prepares to castle.',
      'The rook defends e4. Now the opponent cannot take it.',
      'The opponent chases the bishop with a pawn.',
      'The bishop retreats to a good square: now it aims at f7.',
      'The opponent supports e5 and opens the way for a bishop.',
      'Two benefits: it prepares d4 and gives the bishop a home on c2.',
    ],
    plan:
        "Play h3 to keep the opponent's bishop away from g4. Then take the "
        'centre with d4.',
    careful:
        'Do not rush to win e5 after Bxc6: on 4.Bxc6 dxc6 5.Nxe5 the opponent '
        'plays Qd4, attacks the knight and e4 at once and gets the pawn back.',
  ),
  OpeningLesson.scotch: OpeningText(
    name: 'Scotch Game',
    why:
        'The centre opens as early as move three. The pieces get open lines, '
        'the plan is simple and there is little to memorise: good for those '
        'who like active play.',
    moves: [
      'Takes the centre and opens the way for the queen and bishop.',
      'The opponent puts a pawn in the centre too.',
      'The knight comes out and attacks e5.',
      'The opponent defends e5 with a knight.',
      'Strikes in the centre at once: lines open and the pieces get into play '
          'faster.',
      'The opponent takes, otherwise they could lose e5.',
      'Takes the pawn back. The knight stands very strongly in the centre.',
      'The opponent brings out a knight and attacks e4.',
      'Defends e4 and brings out one more piece.',
      'The opponent pins the knight: if it moves, the king is exposed. So e4 '
          'is in danger again.',
      'Trades knights and wins time to put a bishop on d3.',
      'The opponent takes back with a pawn and strengthens their centre.',
      'The bishop defends e4 and looks towards the kingside. Now you can '
          'castle.',
    ],
    plan:
        'Castle, bring out the last bishop with Bg5 or Bf4 and be ready to '
        'trade with exd5 in the centre.',
    careful:
        'After move four your knight on d4 can be left without a defender: '
        'check which pieces look at it before every move.',
  ),
  OpeningLesson.queensGambit: OpeningText(
    name: "Queen's Gambit",
    why:
        'White offers a side pawn and takes the centre in return. It is '
        'called a gambit, but the pawn almost always comes back. Good for '
        'those who like calm, thoughtful play.',
    moves: [
      'Takes the centre. The queen guards this pawn from the start.',
      'The opponent blocks in the centre.',
      'A side pawn attacks the central one. If the opponent takes, their '
          'pawn leaves the centre.',
      'The opponent took the pawn but gave up the centre.',
      'Opens the way for the bishop and attacks the c4 pawn. Holding on to '
          'it would cost the opponent dearly.',
      'The opponent lets the pawn go and brings out a knight.',
      'The pawn is back and the bishop has a strong square, aiming at f7.',
      "The opponent blocks the bishop's path and opens a way for their own.",
      'The knight comes out and makes room for castling.',
      'The opponent strikes at your centre from the side.',
      'The king is safe. If the opponent takes on d4, you take back with the '
          'pawn and your pieces get open lines.',
    ],
    plan:
        'Bring out the pieces with Nc3 and Qe2 and put a rook on d1. Then '
        'gain space with e4.',
    careful:
        'If the opponent takes c4 and defends it with b5, play a4: their '
        'pawn chain falls apart.',
  ),
  OpeningLesson.london: OpeningText(
    name: 'London System',
    why:
        'Whatever the opponent plays, you set up almost the same way. There '
        'is little to memorise and the king is always safe: good if you do '
        'not want to spend much time on openings.',
    moves: [
      'Takes the centre and opens the way for the c1 bishop.',
      'The opponent blocks in the centre.',
      'The bishop goes out before e3, so it is not stuck behind the pawns. '
          'This is the main idea of the system.',
      'The opponent brings out a knight.',
      'Supports d4 and opens the way for the other bishop.',
      'The opponent supports their centre too.',
      'The knight comes out and controls e5.',
      'The opponent strikes at d4 from the side.',
      'Defends d4 with one more pawn. Your centre is now a solid triangle.',
      'The opponent brings out a knight and adds pressure on d4.',
      'On d2 the knight does not block the c3 pawn and can help with e4.',
      'The opponent wants to trade your strong bishop.',
      'The bishop steps back. If it is taken, you take back with the h pawn '
          'and the rook gets an open line.',
      'The opponent castles.',
      'The second bishop aims at h7: an attack on the kingside starts here.',
    ],
    plan:
        'Put a knight in the centre with Ne5 and support it with f4. Do not '
        'forget to castle.',
    careful:
        'If the opponent plays Qb6, the b2 pawn is attacked. Defend it with '
        'Qb3 or Rb1.',
  ),
  OpeningLesson.english: OpeningText(
    name: 'English Opening',
    why:
        'You control the centre not with pawns but from the side, with a '
        'bishop and a knight. Opponents are often not ready for it. A calm '
        'and flexible game.',
    moves: [
      'A side pawn controls d5, while the central pawns wait for later.',
      'The opponent takes the centre. It looks like a Sicilian Defence with '
          'colours reversed.',
      'The knight comes out and adds pressure on d5.',
      'The opponent brings out a knight and prepares d5.',
      'Makes room for the bishop on g2. From there it sees the whole board.',
      'The opponent opens the centre and attacks c4.',
      'Trades a side pawn for a central one.',
      'The opponent takes back with the knight.',
      'The bishop reaches the long diagonal and attacks the knight on d5 at '
          'once.',
      'The knight retreats to safety, and that costs a move.',
      'The knight comes out, attacks e5 and makes room for castling.',
      'The opponent defends e5.',
      'The king is safe and the g2 bishop protects it well.',
      'The opponent prepares to castle.',
      'Opens the way for the c1 bishop and guards the centre.',
    ],
    plan:
        'Advance on the queenside with a3 and b4 and put a rook on c1. The '
        'g2 bishop helps on that side.',
    careful:
        'Do not trade the g2 bishop for nothing: without it the light squares '
        'around your king become weak.',
  ),
  OpeningLesson.twoKnights: OpeningText(
    name: 'Two Knights Defence',
    why:
        'The most natural answer to 1.e4 is e5: you share the centre equally. '
        'Then you bring out the knights and press e4 at once. A reliable '
        'answer to the Italian Game.',
    moves: [
      'The opponent takes the centre.',
      'You take a share of the centre too and open the way for your bishop.',
      'The opponent attacks e5.',
      'Defends the pawn and puts the knight on its best square.',
      "The opponent's bishop aims at the weak f7.",
      'You do not just defend: you attack e4 yourself.',
      'The opponent defends e4.',
      'Prepares castling. The bishop on e7 is modest but solid.',
      'The opponent castles.',
      'You castle too, and now the rook also guards f7.',
      'The opponent supports e4 with the rook.',
      'Supports e5 and opens the way for the c8 bishop. Your position is '
          'solid.',
    ],
    plan:
        "Try to trade the opponent's strong bishop with Na5. Then go forward "
        'in the centre with c5 or d5.',
    careful:
        'If the opponent plays Ng5 on move four, two pieces attack f7. The '
        "right answer is d5: it blocks the bishop's path.",
  ),
  OpeningLesson.sicilian: OpeningText(
    name: 'Sicilian Defence',
    why:
        'The most popular answer to 1.e4. You trade a side pawn for a central '
        'one and play to win. The game gets sharp, so you need to be careful.',
    moves: [
      'The opponent takes the centre.',
      'Controls d4 from the side. If the opponent plays d4, you will trade.',
      'The opponent prepares d4.',
      "Takes the e5 square, so the opponent's pawn cannot advance. The c8 "
          'bishop also gets a way out.',
      'The opponent opens the centre.',
      'You traded a side pawn for a central one: now you have two central '
          'pawns and the opponent has one.',
      "The opponent's knight comes to the centre.",
      'The knight comes out and attacks e4.',
      'The opponent defends e4.',
      "Takes the b5 square away from the opponent's knight and bishop. It "
          'also prepares b5 later.',
      'The opponent brings out a bishop and plans to castle on the queenside.',
      'Takes the centre and chases the knight on d4.',
      'The knight steps aside.',
      'The bishop comes out and watches d5, the most important square for '
          'you.',
    ],
    plan:
        'Play Be7, castle and Nbd7. Then attack on the queenside with b5, '
        'while your rook works on the c-file.',
    careful:
        'Do not go pawn hunting before your pieces are out: if your king '
        'stays in the centre, the opponent attacks fast.',
  ),
  OpeningLesson.french: OpeningText(
    name: 'French Defence',
    why:
        "You build a solid pawn chain and then hit the opponent's centre. The "
        'plan is always clear: aim at d4. Good for patient players.',
    moves: [
      'The opponent takes the centre.',
      'Prepares d5. You enter the centre a move later, but with solid '
          'support.',
      'The opponent takes the whole centre.',
      'Strikes in the centre and attacks e4.',
      "The opponent's pawn advances and takes space.",
      'Attacks the base of the chain: if d4 falls, e5 becomes weak too.',
      'The opponent supports d4.',
      'The knight comes out and adds pressure on d4.',
      'The opponent defends d4 again.',
      'The queen joins the pressure on d4 and also looks at the b2 pawn. '
          'Here an early queen move is fine: it is hard to chase.',
      'The opponent prepares to castle.',
      'Trades, so that d4 becomes a target with fewer defenders.',
      'The opponent takes back with the pawn.',
      'The second knight heads for f5, where it also attacks d4. All your '
          'pieces work against one target.',
    ],
    plan:
        'Add one more attacker to d4 with Nf5. Then play Bd7 and castle. You '
        'can also break e5 with f6.',
    careful:
        'The c8 bishop gets locked behind the pawns. Remember to bring it '
        'into play through d7.',
  ),
  OpeningLesson.caroKann: OpeningText(
    name: 'Caro-Kann Defence',
    why:
        'One of the most reliable defences to 1.e4. Unlike in the French, the '
        'c8 bishop does not get locked in. Low risk and a solid position: '
        'great for beginners.',
    moves: [
      'The opponent takes the centre.',
      'Prepares d5. If the opponent takes there, you take back with the c '
          'pawn.',
      'The opponent takes the whole centre.',
      'Strikes in the centre and attacks e4.',
      'The opponent defends e4.',
      'Settles the tension in the centre and keeps the way open for the '
          'bishop.',
      'The opponent takes back with the knight.',
      'The bishop goes out before e6 and attacks the knight. This is the '
          'main idea of the defence.',
      'The opponent chases the bishop with the knight.',
      'The bishop stays on its diagonal, just on a safer square.',
      'The opponent brings out a knight and may threaten Ne5.',
      'The knight takes the e5 square away and will support the other knight '
          'on f6.',
      'The opponent wants to trade bishops.',
      "You trade: the opponent's strong bishop is gone and you still have "
          'enough pieces to defend.',
      'The opponent takes back with the queen.',
      'The pawn chain is ready and the other bishop gets a way out. Now e6 '
          'locks nothing in: that bishop was already outside.',
    ],
    plan: 'Play Ngf6, Be7 and castle. After that strike at the centre with c5.',
    careful:
        'When the bishop is on g6, the opponent may try to trap it with '
        'h4-h5. When you see h4, play h6 to give the bishop room.',
  ),
  OpeningLesson.scandinavian: OpeningText(
    name: 'Scandinavian Defence',
    why:
        'You take the game down your own path on move one. The plan is almost '
        'the same whatever the opponent does, so there is little to memorise. '
        'White stands slightly better, but it is handy for beginners.',
    moves: [
      'The opponent takes the centre.',
      'You strike at the centre at once: the opponent cannot play their '
          'favourite opening.',
      'The opponent takes the pawn.',
      'You take back with the queen. The centre is cleared.',
      'The opponent brings out a knight and chases your queen.',
      'On a5 the queen is safe and looks at the knight on c3. It is not easy '
          'to chase there.',
      'The opponent takes the centre.',
      'The knight comes out and controls d5 and e4.',
      'The opponent brings out a knight too.',
      'Opens a way back for the queen and supports d5.',
      "The opponent's bishop aims at f7.",
      'The bishop goes out before e6, otherwise it would be locked in.',
      'The opponent castles.',
      "Blocks the c4 bishop's path to f7 and opens the way for your last "
          'bishop. A solid setup is ready.',
    ],
    plan:
        'Play Nbd7, Be7 and castle. If the queen is in danger, it goes back '
        'to d8 or c7.',
    careful:
        'With the queen on a5, after Bd2 the c3 knight can move away and '
        'suddenly uncover an attack on it. So do not delay c6.',
  ),
  OpeningLesson.queensGambitDeclined: OpeningText(
    name: "Queen's Gambit Declined",
    why:
        'The most classical answer to 1.d4. You do not take the pawn, you '
        'hold the centre. The position is very solid and the pieces go to '
        'natural squares.',
    moves: [
      'The opponent takes the centre.',
      'You block in the centre: now e4 is not easy to play.',
      'The opponent attacks d5.',
      'Instead of taking, you defend the pawn: the centre stays yours and '
          'the f8 bishop gets a way out.',
      'The opponent adds pressure on d5.',
      'The knight comes out and defends d5 again.',
      'The opponent pins your knight: if it moves, the queen is exposed.',
      'Breaks the pin: the knight is free to move again.',
      'The opponent opens the way for the other bishop.',
      'The king is safe and the rook is ready.',
      'The opponent brings out a knight.',
      'You ask the bishop: will you take or leave? The king also gets an '
          'extra square.',
      'The opponent steps back but keeps the pressure.',
      'Prepares a home on b7 for the c8 bishop, the most difficult piece in '
          'this opening.',
    ],
    plan:
        'Play Bb7 and Nbd7. When the pieces are out, open the centre with c5: '
        'that is your main strike.',
    careful:
        'While the knight on f6 is pinned, do not move it before Be7: you '
        'could lose the queen.',
  ),
  OpeningLesson.slav: OpeningText(
    name: 'Slav Defence',
    why:
        'You defend d5 with the c pawn, so the c8 bishop stays free. Solid '
        'and easy to understand: a reliable answer to 1.d4.',
    moves: [
      'The opponent takes the centre.',
      'You block in the centre.',
      'The opponent attacks d5.',
      "Defends d5 but, unlike e6, does not block the bishop's path.",
      'The opponent brings out a knight.',
      'The knight comes out and defends d5 again.',
      'The opponent adds pressure on d5.',
      'Now you take the pawn: the threat to keep it with b5 makes the '
          'opponent spend time.',
      'The opponent stops b5, but the b4 square is now weak.',
      'The bishop comes out and makes e4 harder. That was the point of the '
          'c6 defence.',
      'The opponent wants to win c4 back.',
      'The bishop is already outside, so you can calmly close the chain.',
      'The opponent takes the pawn back.',
      'The bishop goes to b4, weakened by a4, and watches the knight on c3.',
      'The opponent castles.',
      'So do you. All your pieces stand well and the game is about equal.',
    ],
    plan:
        'Bring out the last knight with Nbd7. Then open the centre with e5 '
        'or c5.',
    careful:
        'Do not try to keep the c4 pawn at any price: your pieces would fall '
        'behind.',
  ),
  OpeningLesson.kingsIndian: OpeningText(
    name: "King's Indian Defence",
    why:
        'You let the opponent take the centre and then strike at it. Your '
        'king hides early and you attack yourself. Good for those who like '
        'sharp play.',
    moves: [
      'The opponent takes the centre.',
      'The knight comes out and makes e4 harder.',
      'The opponent takes more space in the centre.',
      'Makes room for the bishop on g7.',
      'The opponent prepares e4.',
      'The bishop is on the long diagonal: when the knight moves away, it '
          'presses d4. It also protects the king well.',
      'The opponent builds a big centre.',
      'Stops e5, which would chase your knight away.',
      'The opponent brings out a knight.',
      'The king is safe. Now you can strike at the centre.',
      'The opponent prepares to castle.',
      'The main strike at the centre. If the opponent takes on e5, you take '
          'back and the queens may be traded.',
      'The opponent castles.',
      'Adds pressure on d4 and makes the opponent decide.',
      'The opponent advances, closes the centre and chases the knight.',
      'The knight goes over to the kingside. The centre is closed, so you '
          'will attack there.',
    ],
    plan:
        "Play Nd7 and f5, then go at the opponent's king with f4 and g5. The "
        'opponent plays c5 on the other side: the faster one wins.',
    careful:
        'Do not let the g7 bishop be traded easily: without it the dark '
        'squares around your king open up.',
  ),
};
