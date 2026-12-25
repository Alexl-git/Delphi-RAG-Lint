unit uClaimSize;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

procedure LongRoutine;
procedure LongRoutineToo(pStart: Integer);
procedure ShortRoutine;
procedure ManyLocals;
function ManyLocalsToo(pCount: Integer): Integer;
procedure FewLocals;
procedure Branchy(pCount: Integer);
function BranchyCase(pKind, pCount: Integer): Integer;
procedure Deep(pCount: Integer);
procedure DeepLoops(pCount: Integer);

var
  Counter: Integer;

implementation

procedure LongRoutine; //~T:routine-too-long
begin
  Inc(Counter, 1);
  Inc(Counter, 2);
  Inc(Counter, 3);
  Inc(Counter, 4);
  Inc(Counter, 5);
  Inc(Counter, 6);
  Inc(Counter, 7);
  Inc(Counter, 8);
  Inc(Counter, 9);
  Inc(Counter, 10);
  Inc(Counter, 11);
  Inc(Counter, 12);
  Inc(Counter, 13);
  Inc(Counter, 14);
  Inc(Counter, 15);
  Inc(Counter, 16);
  Inc(Counter, 17);
  Inc(Counter, 18);
  Inc(Counter, 19);
  Inc(Counter, 20);
  Inc(Counter, 21);
  Inc(Counter, 22);
  Inc(Counter, 23);
  Inc(Counter, 24);
  Inc(Counter, 25);
  Inc(Counter, 26);
  Inc(Counter, 27);
  Inc(Counter, 28);
  Inc(Counter, 29);
  Inc(Counter, 30);
  Inc(Counter, 31);
  Inc(Counter, 32);
  Inc(Counter, 33);
  Inc(Counter, 34);
  Inc(Counter, 35);
  Inc(Counter, 36);
  Inc(Counter, 37);
  Inc(Counter, 38);
  Inc(Counter, 39);
  Inc(Counter, 40);
  Inc(Counter, 41);
  Inc(Counter, 42);
  Inc(Counter, 43);
  Inc(Counter, 44);
  Inc(Counter, 45);
  Inc(Counter, 46);
  Inc(Counter, 47);
  Inc(Counter, 48);
  Inc(Counter, 49);
  Inc(Counter, 50);
  Inc(Counter, 51);
  Inc(Counter, 52);
  Inc(Counter, 53);
  Inc(Counter, 54);
  Inc(Counter, 55);
  Inc(Counter, 56);
  Inc(Counter, 57);
  Inc(Counter, 58);
  Inc(Counter, 59);
  Inc(Counter, 60);
  Inc(Counter, 61);
  Inc(Counter, 62);
  Inc(Counter, 63);
  Inc(Counter, 64);
  Inc(Counter, 65);
  Inc(Counter, 66);
  Inc(Counter, 67);
  Inc(Counter, 68);
  Inc(Counter, 69);
  Inc(Counter, 70);
  Inc(Counter, 71);
  Inc(Counter, 72);
  Inc(Counter, 73);
  Inc(Counter, 74);
  Inc(Counter, 75);
  Inc(Counter, 76);
  Inc(Counter, 77);
  Inc(Counter, 78);
  Inc(Counter, 79);
  Inc(Counter, 80);
  Inc(Counter, 81);
  Inc(Counter, 82);
  Inc(Counter, 83);
  Inc(Counter, 84);
  Inc(Counter, 85);
  Inc(Counter, 86);
  Inc(Counter, 87);
  Inc(Counter, 88);
  Inc(Counter, 89);
  Inc(Counter, 90);
  Inc(Counter, 91);
  Inc(Counter, 92);
  Inc(Counter, 93);
  Inc(Counter, 94);
  Inc(Counter, 95);
  Inc(Counter, 96);
  Inc(Counter, 97);
  Inc(Counter, 98);
  Inc(Counter, 99);
  Inc(Counter, 100);
  Inc(Counter, 101);
  Inc(Counter, 102);
  Inc(Counter, 103);
  Inc(Counter, 104);
  Inc(Counter, 105);
  Inc(Counter, 106);
  Inc(Counter, 107);
  Inc(Counter, 108);
  Inc(Counter, 109);
  Inc(Counter, 110);
  Inc(Counter, 111);
  Inc(Counter, 112);
  Inc(Counter, 113);
  Inc(Counter, 114);
  Inc(Counter, 115);
  Inc(Counter, 116);
  Inc(Counter, 117);
  Inc(Counter, 118);
  Inc(Counter, 119);
  Inc(Counter, 120);
  Inc(Counter, 121);
  Inc(Counter, 122);
  Inc(Counter, 123);
  Inc(Counter, 124);
  Inc(Counter, 125);
  Inc(Counter, 126);
  Inc(Counter, 127);
  Inc(Counter, 128);
  Inc(Counter, 129);
  Inc(Counter, 130);
  Inc(Counter, 131);
  Inc(Counter, 132);
  Inc(Counter, 133);
  Inc(Counter, 134);
  Inc(Counter, 135);
  Inc(Counter, 136);
  Inc(Counter, 137);
  Inc(Counter, 138);
  Inc(Counter, 139);
  Inc(Counter, 140);
  Inc(Counter, 141);
  Inc(Counter, 142);
  Inc(Counter, 143);
  Inc(Counter, 144);
  Inc(Counter, 145);
  Inc(Counter, 146);
  Inc(Counter, 147);
  Inc(Counter, 148);
  Inc(Counter, 149);
  Inc(Counter, 150);
  Inc(Counter, 151);
  Inc(Counter, 152);
  Inc(Counter, 153);
  Inc(Counter, 154);
  Inc(Counter, 155);
  Inc(Counter, 156);
  Inc(Counter, 157);
  Inc(Counter, 158);
  Inc(Counter, 159);
  Inc(Counter, 160);
  Inc(Counter, 161);
  Inc(Counter, 162);
  Inc(Counter, 163);
  Inc(Counter, 164);
  Inc(Counter, 165);
  Inc(Counter, 166);
  Inc(Counter, 167);
  Inc(Counter, 168);
  Inc(Counter, 169);
  Inc(Counter, 170);
  Inc(Counter, 171);
  Inc(Counter, 172);
  Inc(Counter, 173);
  Inc(Counter, 174);
  Inc(Counter, 175);
  Inc(Counter, 176);
  Inc(Counter, 177);
  Inc(Counter, 178);
  Inc(Counter, 179);
  Inc(Counter, 180);
  Inc(Counter, 181);
  Inc(Counter, 182);
  Inc(Counter, 183);
  Inc(Counter, 184);
  Inc(Counter, 185);
  Inc(Counter, 186);
  Inc(Counter, 187);
  Inc(Counter, 188);
  Inc(Counter, 189);
  Inc(Counter, 190);
  Inc(Counter, 191);
  Inc(Counter, 192);
  Inc(Counter, 193);
  Inc(Counter, 194);
  Inc(Counter, 195);
  Inc(Counter, 196);
  Inc(Counter, 197);
  Inc(Counter, 198);
  Inc(Counter, 199);
  Inc(Counter, 200);
  Inc(Counter, 201);
  Inc(Counter, 202);
  Inc(Counter, 203);
  Inc(Counter, 204);
  Inc(Counter, 205);
  Inc(Counter, 206);
  Inc(Counter, 207);
  Inc(Counter, 208);
  Inc(Counter, 209);
  Inc(Counter, 210);
  Inc(Counter, 211);
  Inc(Counter, 212);
  Inc(Counter, 213);
  Inc(Counter, 214);
  Inc(Counter, 215);
  Inc(Counter, 216);
  Inc(Counter, 217);
  Inc(Counter, 218);
  Inc(Counter, 219);
  Inc(Counter, 220);
  Inc(Counter, 221);
  Inc(Counter, 222);
  Inc(Counter, 223);
  Inc(Counter, 224);
  Inc(Counter, 225);
  Inc(Counter, 226);
  Inc(Counter, 227);
  Inc(Counter, 228);
  Inc(Counter, 229);
  Inc(Counter, 230);
  Inc(Counter, 231);
  Inc(Counter, 232);
  Inc(Counter, 233);
  Inc(Counter, 234);
  Inc(Counter, 235);
  Inc(Counter, 236);
  Inc(Counter, 237);
  Inc(Counter, 238);
  Inc(Counter, 239);
  Inc(Counter, 240);
  Inc(Counter, 241);
  Inc(Counter, 242);
  Inc(Counter, 243);
  Inc(Counter, 244);
  Inc(Counter, 245);
  Inc(Counter, 246);
  Inc(Counter, 247);
  Inc(Counter, 248);
  Inc(Counter, 249);
  Inc(Counter, 250);
  Inc(Counter, 251);
  Inc(Counter, 252);
  Inc(Counter, 253);
  Inc(Counter, 254);
  Inc(Counter, 255);
  Inc(Counter, 256);
  Inc(Counter, 257);
  Inc(Counter, 258);
  Inc(Counter, 259);
  Inc(Counter, 260);
end;

procedure LongRoutineToo(pStart: Integer); //~V:routine-too-long
begin
  if pStart > 0 then
  begin
    Counter:= Counter + pStart * 1;
    Counter:= Counter + pStart * 2;
    Counter:= Counter + pStart * 3;
    Counter:= Counter + pStart * 4;
    Counter:= Counter + pStart * 5;
    Counter:= Counter + pStart * 6;
    Counter:= Counter + pStart * 7;
    Counter:= Counter + pStart * 8;
    Counter:= Counter + pStart * 9;
    Counter:= Counter + pStart * 10;
    Counter:= Counter + pStart * 11;
    Counter:= Counter + pStart * 12;
    Counter:= Counter + pStart * 13;
    Counter:= Counter + pStart * 14;
    Counter:= Counter + pStart * 15;
    Counter:= Counter + pStart * 16;
    Counter:= Counter + pStart * 17;
    Counter:= Counter + pStart * 18;
    Counter:= Counter + pStart * 19;
    Counter:= Counter + pStart * 20;
    Counter:= Counter + pStart * 21;
    Counter:= Counter + pStart * 22;
    Counter:= Counter + pStart * 23;
    Counter:= Counter + pStart * 24;
    Counter:= Counter + pStart * 25;
    Counter:= Counter + pStart * 26;
    Counter:= Counter + pStart * 27;
    Counter:= Counter + pStart * 28;
    Counter:= Counter + pStart * 29;
    Counter:= Counter + pStart * 30;
    Counter:= Counter + pStart * 31;
    Counter:= Counter + pStart * 32;
    Counter:= Counter + pStart * 33;
    Counter:= Counter + pStart * 34;
    Counter:= Counter + pStart * 35;
    Counter:= Counter + pStart * 36;
    Counter:= Counter + pStart * 37;
    Counter:= Counter + pStart * 38;
    Counter:= Counter + pStart * 39;
    Counter:= Counter + pStart * 40;
    Counter:= Counter + pStart * 41;
    Counter:= Counter + pStart * 42;
    Counter:= Counter + pStart * 43;
    Counter:= Counter + pStart * 44;
    Counter:= Counter + pStart * 45;
    Counter:= Counter + pStart * 46;
    Counter:= Counter + pStart * 47;
    Counter:= Counter + pStart * 48;
    Counter:= Counter + pStart * 49;
    Counter:= Counter + pStart * 50;
    Counter:= Counter + pStart * 51;
    Counter:= Counter + pStart * 52;
    Counter:= Counter + pStart * 53;
    Counter:= Counter + pStart * 54;
    Counter:= Counter + pStart * 55;
    Counter:= Counter + pStart * 56;
    Counter:= Counter + pStart * 57;
    Counter:= Counter + pStart * 58;
    Counter:= Counter + pStart * 59;
    Counter:= Counter + pStart * 60;
    Counter:= Counter + pStart * 61;
    Counter:= Counter + pStart * 62;
    Counter:= Counter + pStart * 63;
    Counter:= Counter + pStart * 64;
    Counter:= Counter + pStart * 65;
    Counter:= Counter + pStart * 66;
    Counter:= Counter + pStart * 67;
    Counter:= Counter + pStart * 68;
    Counter:= Counter + pStart * 69;
    Counter:= Counter + pStart * 70;
    Counter:= Counter + pStart * 71;
    Counter:= Counter + pStart * 72;
    Counter:= Counter + pStart * 73;
    Counter:= Counter + pStart * 74;
    Counter:= Counter + pStart * 75;
    Counter:= Counter + pStart * 76;
    Counter:= Counter + pStart * 77;
    Counter:= Counter + pStart * 78;
    Counter:= Counter + pStart * 79;
    Counter:= Counter + pStart * 80;
    Counter:= Counter + pStart * 81;
    Counter:= Counter + pStart * 82;
    Counter:= Counter + pStart * 83;
    Counter:= Counter + pStart * 84;
    Counter:= Counter + pStart * 85;
    Counter:= Counter + pStart * 86;
    Counter:= Counter + pStart * 87;
    Counter:= Counter + pStart * 88;
    Counter:= Counter + pStart * 89;
    Counter:= Counter + pStart * 90;
    Counter:= Counter + pStart * 91;
    Counter:= Counter + pStart * 92;
    Counter:= Counter + pStart * 93;
    Counter:= Counter + pStart * 94;
    Counter:= Counter + pStart * 95;
    Counter:= Counter + pStart * 96;
    Counter:= Counter + pStart * 97;
    Counter:= Counter + pStart * 98;
    Counter:= Counter + pStart * 99;
    Counter:= Counter + pStart * 100;
    Counter:= Counter + pStart * 101;
    Counter:= Counter + pStart * 102;
    Counter:= Counter + pStart * 103;
    Counter:= Counter + pStart * 104;
    Counter:= Counter + pStart * 105;
    Counter:= Counter + pStart * 106;
    Counter:= Counter + pStart * 107;
    Counter:= Counter + pStart * 108;
    Counter:= Counter + pStart * 109;
    Counter:= Counter + pStart * 110;
    Counter:= Counter + pStart * 111;
    Counter:= Counter + pStart * 112;
    Counter:= Counter + pStart * 113;
    Counter:= Counter + pStart * 114;
    Counter:= Counter + pStart * 115;
    Counter:= Counter + pStart * 116;
    Counter:= Counter + pStart * 117;
    Counter:= Counter + pStart * 118;
    Counter:= Counter + pStart * 119;
    Counter:= Counter + pStart * 120;
    Counter:= Counter + pStart * 121;
    Counter:= Counter + pStart * 122;
    Counter:= Counter + pStart * 123;
    Counter:= Counter + pStart * 124;
    Counter:= Counter + pStart * 125;
    Counter:= Counter + pStart * 126;
    Counter:= Counter + pStart * 127;
    Counter:= Counter + pStart * 128;
    Counter:= Counter + pStart * 129;
    Counter:= Counter + pStart * 130;
    Counter:= Counter + pStart * 131;
    Counter:= Counter + pStart * 132;
    Counter:= Counter + pStart * 133;
    Counter:= Counter + pStart * 134;
    Counter:= Counter + pStart * 135;
    Counter:= Counter + pStart * 136;
    Counter:= Counter + pStart * 137;
    Counter:= Counter + pStart * 138;
    Counter:= Counter + pStart * 139;
    Counter:= Counter + pStart * 140;
    Counter:= Counter + pStart * 141;
    Counter:= Counter + pStart * 142;
    Counter:= Counter + pStart * 143;
    Counter:= Counter + pStart * 144;
    Counter:= Counter + pStart * 145;
    Counter:= Counter + pStart * 146;
    Counter:= Counter + pStart * 147;
    Counter:= Counter + pStart * 148;
    Counter:= Counter + pStart * 149;
    Counter:= Counter + pStart * 150;
    Counter:= Counter + pStart * 151;
    Counter:= Counter + pStart * 152;
    Counter:= Counter + pStart * 153;
    Counter:= Counter + pStart * 154;
    Counter:= Counter + pStart * 155;
    Counter:= Counter + pStart * 156;
    Counter:= Counter + pStart * 157;
    Counter:= Counter + pStart * 158;
    Counter:= Counter + pStart * 159;
    Counter:= Counter + pStart * 160;
    Counter:= Counter + pStart * 161;
    Counter:= Counter + pStart * 162;
    Counter:= Counter + pStart * 163;
    Counter:= Counter + pStart * 164;
    Counter:= Counter + pStart * 165;
    Counter:= Counter + pStart * 166;
    Counter:= Counter + pStart * 167;
    Counter:= Counter + pStart * 168;
    Counter:= Counter + pStart * 169;
    Counter:= Counter + pStart * 170;
    Counter:= Counter + pStart * 171;
    Counter:= Counter + pStart * 172;
    Counter:= Counter + pStart * 173;
    Counter:= Counter + pStart * 174;
    Counter:= Counter + pStart * 175;
    Counter:= Counter + pStart * 176;
    Counter:= Counter + pStart * 177;
    Counter:= Counter + pStart * 178;
    Counter:= Counter + pStart * 179;
    Counter:= Counter + pStart * 180;
    Counter:= Counter + pStart * 181;
    Counter:= Counter + pStart * 182;
    Counter:= Counter + pStart * 183;
    Counter:= Counter + pStart * 184;
    Counter:= Counter + pStart * 185;
    Counter:= Counter + pStart * 186;
    Counter:= Counter + pStart * 187;
    Counter:= Counter + pStart * 188;
    Counter:= Counter + pStart * 189;
    Counter:= Counter + pStart * 190;
    Counter:= Counter + pStart * 191;
    Counter:= Counter + pStart * 192;
    Counter:= Counter + pStart * 193;
    Counter:= Counter + pStart * 194;
    Counter:= Counter + pStart * 195;
    Counter:= Counter + pStart * 196;
    Counter:= Counter + pStart * 197;
    Counter:= Counter + pStart * 198;
    Counter:= Counter + pStart * 199;
    Counter:= Counter + pStart * 200;
    Counter:= Counter + pStart * 201;
    Counter:= Counter + pStart * 202;
    Counter:= Counter + pStart * 203;
    Counter:= Counter + pStart * 204;
    Counter:= Counter + pStart * 205;
    Counter:= Counter + pStart * 206;
    Counter:= Counter + pStart * 207;
    Counter:= Counter + pStart * 208;
    Counter:= Counter + pStart * 209;
    Counter:= Counter + pStart * 210;
    Counter:= Counter + pStart * 211;
    Counter:= Counter + pStart * 212;
    Counter:= Counter + pStart * 213;
    Counter:= Counter + pStart * 214;
    Counter:= Counter + pStart * 215;
    Counter:= Counter + pStart * 216;
    Counter:= Counter + pStart * 217;
    Counter:= Counter + pStart * 218;
    Counter:= Counter + pStart * 219;
    Counter:= Counter + pStart * 220;
    Counter:= Counter + pStart * 221;
    Counter:= Counter + pStart * 222;
    Counter:= Counter + pStart * 223;
    Counter:= Counter + pStart * 224;
    Counter:= Counter + pStart * 225;
    Counter:= Counter + pStart * 226;
    Counter:= Counter + pStart * 227;
    Counter:= Counter + pStart * 228;
    Counter:= Counter + pStart * 229;
    Counter:= Counter + pStart * 230;
    Counter:= Counter + pStart * 231;
    Counter:= Counter + pStart * 232;
    Counter:= Counter + pStart * 233;
    Counter:= Counter + pStart * 234;
    Counter:= Counter + pStart * 235;
    Counter:= Counter + pStart * 236;
    Counter:= Counter + pStart * 237;
    Counter:= Counter + pStart * 238;
    Counter:= Counter + pStart * 239;
    Counter:= Counter + pStart * 240;
    Counter:= Counter + pStart * 241;
    Counter:= Counter + pStart * 242;
    Counter:= Counter + pStart * 243;
    Counter:= Counter + pStart * 244;
    Counter:= Counter + pStart * 245;
    Counter:= Counter + pStart * 246;
    Counter:= Counter + pStart * 247;
    Counter:= Counter + pStart * 248;
    Counter:= Counter + pStart * 249;
    Counter:= Counter + pStart * 250;
    Counter:= Counter + pStart * 251;
    Counter:= Counter + pStart * 252;
    Counter:= Counter + pStart * 253;
    Counter:= Counter + pStart * 254;
    Counter:= Counter + pStart * 255;
    Counter:= Counter + pStart * 256;
    Counter:= Counter + pStart * 257;
    Counter:= Counter + pStart * 258;
    Counter:= Counter + pStart * 259;
    Counter:= Counter + pStart * 260;
  end;
end;

procedure ShortRoutine; //~N:routine-too-long N:cyclomatic N:cognitive
begin
  Inc(Counter);
end;

procedure ManyLocals; //~T:many-locals
var
  V1: Integer;
  V2: Integer;
  V3: Integer;
  V4: Integer;
  V5: Integer;
  V6: Integer;
  V7: Integer;
  V8: Integer;
  V9: Integer;
  V10: Integer;
  V11: Integer;
  V12: Integer;
  V13: Integer;
  V14: Integer;
  V15: Integer;
  V16: Integer;
  V17: Integer;
  V18: Integer;
  V19: Integer;
  V20: Integer;
  V21: Integer;
  V22: Integer;
  V23: Integer;
  V24: Integer;
  V25: Integer;
  V26: Integer;
  V27: Integer;
begin
  V1:= 1; Inc(Counter, V1);
  V2:= 2; Inc(Counter, V2);
  V3:= 3; Inc(Counter, V3);
  V4:= 4; Inc(Counter, V4);
  V5:= 5; Inc(Counter, V5);
  V6:= 6; Inc(Counter, V6);
  V7:= 7; Inc(Counter, V7);
  V8:= 8; Inc(Counter, V8);
  V9:= 9; Inc(Counter, V9);
  V10:= 10; Inc(Counter, V10);
  V11:= 11; Inc(Counter, V11);
  V12:= 12; Inc(Counter, V12);
  V13:= 13; Inc(Counter, V13);
  V14:= 14; Inc(Counter, V14);
  V15:= 15; Inc(Counter, V15);
  V16:= 16; Inc(Counter, V16);
  V17:= 17; Inc(Counter, V17);
  V18:= 18; Inc(Counter, V18);
  V19:= 19; Inc(Counter, V19);
  V20:= 20; Inc(Counter, V20);
  V21:= 21; Inc(Counter, V21);
  V22:= 22; Inc(Counter, V22);
  V23:= 23; Inc(Counter, V23);
  V24:= 24; Inc(Counter, V24);
  V25:= 25; Inc(Counter, V25);
  V26:= 26; Inc(Counter, V26);
  V27:= 27; Inc(Counter, V27);
end;

function ManyLocalsToo(pCount: Integer): Integer; //~G:many-locals
begin
  Result:= 0;
  var W1: Integer:= pCount + 1; Inc(Result, W1);
  var W2: Integer:= pCount + 2; Inc(Result, W2);
  var W3: Integer:= pCount + 3; Inc(Result, W3);
  var W4: Integer:= pCount + 4; Inc(Result, W4);
  var W5: Integer:= pCount + 5; Inc(Result, W5);
  var W6: Integer:= pCount + 6; Inc(Result, W6);
  var W7: Integer:= pCount + 7; Inc(Result, W7);
  var W8: Integer:= pCount + 8; Inc(Result, W8);
  var W9: Integer:= pCount + 9; Inc(Result, W9);
  var W10: Integer:= pCount + 10; Inc(Result, W10);
  var W11: Integer:= pCount + 11; Inc(Result, W11);
  var W12: Integer:= pCount + 12; Inc(Result, W12);
  var W13: Integer:= pCount + 13; Inc(Result, W13);
  var W14: Integer:= pCount + 14; Inc(Result, W14);
  var W15: Integer:= pCount + 15; Inc(Result, W15);
  var W16: Integer:= pCount + 16; Inc(Result, W16);
  var W17: Integer:= pCount + 17; Inc(Result, W17);
  var W18: Integer:= pCount + 18; Inc(Result, W18);
  var W19: Integer:= pCount + 19; Inc(Result, W19);
  var W20: Integer:= pCount + 20; Inc(Result, W20);
  var W21: Integer:= pCount + 21; Inc(Result, W21);
  var W22: Integer:= pCount + 22; Inc(Result, W22);
  var W23: Integer:= pCount + 23; Inc(Result, W23);
  var W24: Integer:= pCount + 24; Inc(Result, W24);
  var W25: Integer:= pCount + 25; Inc(Result, W25);
  var W26: Integer:= pCount + 26; Inc(Result, W26);
  var W27: Integer:= pCount + 27; Inc(Result, W27);
end;

procedure FewLocals; //~N:many-locals
var
  A, B: Integer;
begin
  A:= 1;
  B:= A;
  Counter:= B;
end;

procedure Branchy(pCount: Integer); //~T:cyclomatic
begin
  if pCount = 1 then
    Inc(Counter, 1);
  if pCount = 2 then
    Inc(Counter, 2);
  if pCount = 3 then
    Inc(Counter, 3);
  if pCount = 4 then
    Inc(Counter, 4);
  if pCount = 5 then
    Inc(Counter, 5);
  if pCount = 6 then
    Inc(Counter, 6);
  if pCount = 7 then
    Inc(Counter, 7);
  if pCount = 8 then
    Inc(Counter, 8);
  if pCount = 9 then
    Inc(Counter, 9);
  if pCount = 10 then
    Inc(Counter, 10);
  if pCount = 11 then
    Inc(Counter, 11);
  if pCount = 12 then
    Inc(Counter, 12);
  if pCount = 13 then
    Inc(Counter, 13);
  if pCount = 14 then
    Inc(Counter, 14);
  if pCount = 15 then
    Inc(Counter, 15);
  if pCount = 16 then
    Inc(Counter, 16);
  if pCount = 17 then
    Inc(Counter, 17);
  if pCount = 18 then
    Inc(Counter, 18);
  if pCount = 19 then
    Inc(Counter, 19);
  if pCount = 20 then
    Inc(Counter, 20);
  if pCount = 21 then
    Inc(Counter, 21);
  if pCount = 22 then
    Inc(Counter, 22);
  if pCount = 23 then
    Inc(Counter, 23);
  if pCount = 24 then
    Inc(Counter, 24);
  if pCount = 25 then
    Inc(Counter, 25);
  if pCount = 26 then
    Inc(Counter, 26);
  if pCount = 27 then
    Inc(Counter, 27);
  if pCount = 28 then
    Inc(Counter, 28);
  if pCount = 29 then
    Inc(Counter, 29);
  if pCount = 30 then
    Inc(Counter, 30);
  if pCount = 31 then
    Inc(Counter, 31);
  if pCount = 32 then
    Inc(Counter, 32);
end;

function BranchyCase(pKind, pCount: Integer): Integer; //~G:cyclomatic
begin
  Result:= 0;
  case pKind of
    1: Result:= pCount + 1;
    2: Result:= pCount + 2;
    3: Result:= pCount + 3;
    4: Result:= pCount + 4;
    5: Result:= pCount + 5;
    6: Result:= pCount + 6;
    7: Result:= pCount + 7;
    8: Result:= pCount + 8;
    9: Result:= pCount + 9;
    10: Result:= pCount + 10;
    11: Result:= pCount + 11;
    12: Result:= pCount + 12;
    13: Result:= pCount + 13;
    14: Result:= pCount + 14;
    15: Result:= pCount + 15;
    16: Result:= pCount + 16;
    17: Result:= pCount + 17;
    18: Result:= pCount + 18;
    19: Result:= pCount + 19;
    20: Result:= pCount + 20;
    21: Result:= pCount + 21;
    22: Result:= pCount + 22;
    23: Result:= pCount + 23;
    24: Result:= pCount + 24;
    25: Result:= pCount + 25;
    26: Result:= pCount + 26;
    27: Result:= pCount + 27;
    28: Result:= pCount + 28;
    29: Result:= pCount + 29;
    30: Result:= pCount + 30;
    31: Result:= pCount + 31;
    32: Result:= pCount + 32;
  end;
end;

procedure Deep(pCount: Integer); //~T:cognitive
begin
  if pCount > 1 then
  begin
    Inc(Counter);
    if pCount > 2 then
    begin
      Inc(Counter);
      if pCount > 3 then
      begin
        Inc(Counter);
        if pCount > 4 then
        begin
          Inc(Counter);
          if pCount > 5 then
          begin
            Inc(Counter);
            if pCount > 6 then
            begin
              Inc(Counter);
              if pCount > 7 then
              begin
                Inc(Counter);
                if pCount > 8 then
                begin
                  Inc(Counter);
                  if pCount > 9 then
                  begin
                    Inc(Counter);
                    if pCount > 10 then
                    begin
                      Inc(Counter);
                      if pCount > 11 then
                      begin
                        Inc(Counter);
                        if pCount > 12 then
                        begin
                          Inc(Counter);
                        end;
                      end;
                    end;
                  end;
                end;
              end;
            end;
          end;
        end;
      end;
    end;
  end;
end;

procedure DeepLoops(pCount: Integer); //~V:cognitive
begin
  for var I1: Integer:= 1 to pCount do
    while Counter < 1 do
      if (pCount > 1) and (Counter > 0) or (pCount = 0) then
        for var J1: Integer:= 1 to 3 do
          if J1 > I1 then
            Inc(Counter)
          else
            Dec(Counter);
  for var I2: Integer:= 1 to pCount do
    while Counter < 2 do
      if (pCount > 2) and (Counter > 0) or (pCount = 0) then
        for var J2: Integer:= 1 to 3 do
          if J2 > I2 then
            Inc(Counter)
          else
            Dec(Counter);
  for var I3: Integer:= 1 to pCount do
    while Counter < 3 do
      if (pCount > 3) and (Counter > 0) or (pCount = 0) then
        for var J3: Integer:= 1 to 3 do
          if J3 > I3 then
            Inc(Counter)
          else
            Dec(Counter);
  for var I4: Integer:= 1 to pCount do
    while Counter < 4 do
      if (pCount > 4) and (Counter > 0) or (pCount = 0) then
        for var J4: Integer:= 1 to 3 do
          if J4 > I4 then
            Inc(Counter)
          else
            Dec(Counter);
  for var I5: Integer:= 1 to pCount do
    while Counter < 5 do
      if (pCount > 5) and (Counter > 0) or (pCount = 0) then
        for var J5: Integer:= 1 to 3 do
          if J5 > I5 then
            Inc(Counter)
          else
            Dec(Counter);
end;

end.
