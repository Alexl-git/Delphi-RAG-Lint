unit uCases;

{ case-same-branches: a branch marked HIT repeats an earlier one; the others are rows of a table or differ in a part that this build leaves out. }

interface

uses
  System.SysUtils;

type
  TKind = (kiPlain, kiText, kiRoff, kiScript, kiRaster, kiTroff, kiLast);

procedure Rows(pKind: TKind);
procedure Phone(pKind: TKind);
function Letter(pKind: TKind): string;
procedure Speak(pKind: TKind);
procedure Two(pKind: TKind);
procedure Remarks(pKind: TKind);
procedure Few(pKind: TKind);

implementation

resourcestring
  SPlain  = 'plain';
  SRoffs  = 'Roff';
  SScript = 'script';
  SRaster = 'raster';
  STroff  = 'troff';

var
  Offset: Integer;
  Data  : string;

procedure Hangup(pForced: Boolean);
begin
  if pForced then Inc(Offset);
end;

procedure Tell(pKind: TKind; const pText: string);
begin
  Data := IntToStr(Ord(pKind)) + pText;
end;

{ silent: one short statement for each label, written with begin .. end }
procedure Rows(pKind: TKind);
begin
  case pKind of
    kiPlain:
      begin
        Offset := 1;
      end;
    kiText:
      begin
        Offset := -1;
      end;
    kiRoff:
      begin
        Offset := 1;
      end;
    kiScript:
      begin
        Hangup(True); // the same call for another reason
      end;
    kiRaster:
      begin
        Hangup(True);
      end;
  end;
end;

{ silent: the lines of a debug build differ }
procedure Phone(pKind: TKind);
begin
  case pKind of
    kiPlain:
      begin
        Hangup(True);
        Inc(Offset);
        {$IFDEF RIGHTSHARE_TRACE}
        Writeln('out of service');
        {$ENDIF}
      end;
    kiText:
      begin
        Hangup(True);
        Inc(Offset);
        {$IFDEF RIGHTSHARE_TRACE}
        Writeln('down for maintenance');
        {$ENDIF}
      end;
    kiRoff:
      begin
        Hangup(False);
        Inc(Offset);
        {$IFDEF RIGHTSHARE_TRACE}
        Writeln('busy');
        {$ENDIF}
      end;
    kiScript: // HIT case-same-branches
      begin
        Hangup(False);
        Inc(Offset);
        {$IFDEF RIGHTSHARE_TRACE}
        Writeln('busy');
        {$ENDIF}
      end;
  end;
end;

{ every row has a letter of its own, only the last one kept that of its original }
function Letter(pKind: TKind): string;
begin
  case pKind of
    kiText:
      begin
        Data := Data + 'ldfA';
      end;
    kiRoff:
      begin
        Data := Data + 'ndfA';
      end;
    kiScript:
      begin
        Data := Data + 'odfA';
      end;
    kiRaster:
      begin
        Data := Data + 'vdfA';
      end;
    kiTroff: // HIT case-same-branches
      begin
        Data := Data + 'ldfA';
      end;
  end;
  Result := Data;
end;

{ every row hands over the text of its own label; one hands over that of another }
procedure Speak(pKind: TKind);
begin
  case pKind of
    kiPlain:
      Tell(pKind,
        SPlain);
    kiText:
      Tell(pKind,
        SRaster);
    kiRoff:
      Tell(pKind,
        SRoffs);
    kiScript:
      Tell(pKind,
        SScript);
    kiRaster: // HIT case-same-branches
      Tell(pKind,
        SRaster);
    kiTroff:
      Tell(pKind,
        STroff);
  end;
end;

{ two statements are more than a row }
procedure Two(pKind: TKind);
begin
  case pKind of
    kiPlain:
      begin
        Hangup(False);
        Data := '';
      end;
    kiText: Data := 'x';
    kiRoff: // HIT case-same-branches
      begin
        Hangup(False);
        Data := '';
      end;
  end;
end;

{ silent: branches that hold a comment only, and one call on two lines }
procedure Remarks(pKind: TKind);
begin
  case pKind of
    kiPlain:
      begin
        // not implemented
      end;
    kiText:
      begin
        // not implemented
      end;
    kiRoff:
      begin
        Hangup(Offset >
          100);
      end;
    kiScript:
      begin
        Hangup(Offset >
          100);
      end;
    kiRaster:
      if Offset > 100 then
        Hangup(True);
    kiTroff: // HIT case-same-branches
      if Offset > 100 then
        Hangup(True);
  end;
end;

{ silent: of two texts nobody can say which one is the copy }
procedure Few(pKind: TKind);
begin
  case pKind of
    kiPlain:
      begin
        Data := 'one';
      end;
    kiText:
      begin
        Data := 'two';
      end;
    kiRoff:
      begin
        Data := 'one';
      end;
  end;
end;

end.