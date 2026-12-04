unit Inspplan;
interface
uses Insprslt;
type
  TEWorksPlan = class(TObject)
    fConfLevel: Integer;
    fInspMode: Integer;
    procedure Run(P: Pointer);
  end;
implementation
procedure TEWorksPlan.Run(P: Pointer);
var
  sscorr: Integer;
  IDs: array of REWClassConv;
begin
  sscorr := EWclassconv[(3 - 1)].SampCorr;
  sscorr := EWclassconv[(3 - fInspMode)].CharClass;
  sscorr := EWclassconv[fConfLevel * 2 + (3 - fInspMode) * 4].SampCorr;
  sscorr := IDs[High(IDs)].SampCorr;
  sscorr := EWclassconv[3 - fInspMode].SampCorr;
  sscorr := IDs[fConfLevel].CharClass;
  sscorr := PREWClassConv(P)^.SampCorr;
  sscorr := PREWClassConv(P).CharClass;
end;
end.
