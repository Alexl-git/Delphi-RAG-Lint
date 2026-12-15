unit RFConfig;

{ Fixture lane v169 RULES-FOLLOW (owner ruling 2026-12-15).
    RegisterLiveRoot    -- called by the program body: live
    RegisterShared      -- called by the live root AND the dead server root: live, silent
    RegisterDeadServer  -- nothing calls it, holds registrations: the ROOT, fires
    RegisterDeadHelper  -- holds registrations, reached only from RegisterDeadServer: silent
    RegisterDeadTop     -- nothing calls it, holds no registration itself: the ROOT, fires
    RegisterDeadLeaf    -- holds registrations, reached only from RegisterDeadTop: silent
    RegisterCycleA/B    -- call each other and nothing else calls them: no caller-free root,
                           so each owner stays reported (a dead chain never goes silent) }

interface

procedure RegisterLiveRoot;
procedure RegisterDeadServer;
procedure RegisterDeadTop;
procedure RegisterCycleA;
procedure RegisterCycleB;

implementation

uses
  RFTypes;

procedure RegisterShared;
begin
  GlobalContainer.RegisterType<TRfB>.Implements<IRfB>;
end;

procedure RegisterLiveRoot;
begin
  GlobalContainer.RegisterType<TRfA>.Implements<IRfA>;
  RegisterShared;
end;

procedure RegisterDeadHelper;
begin
  GlobalContainer.RegisterType<TRfD>.Implements<IRfD>;
end;

procedure RegisterDeadServer; // FIRE di-registration-unreachable
begin
  GlobalContainer.RegisterType<TRfC>.Implements<IRfC>;
  RegisterDeadHelper;
  RegisterShared;
end;

procedure RegisterDeadLeaf;
begin
  GlobalContainer.RegisterType<TRfC>.Implements<IRfC>('leaf');
end;

procedure RegisterDeadTop; // FIRE di-registration-unreachable
begin
  RegisterDeadLeaf;
end;

procedure RegisterCycleA; // FIRE di-registration-unreachable
begin
  GlobalContainer.RegisterType<TRfD>.Implements<IRfD>('cycleA');
  RegisterCycleB;
end;

procedure RegisterCycleB; // FIRE di-registration-unreachable
begin
  GlobalContainer.RegisterType<TRfD>.Implements<IRfD>('cycleB');
  RegisterCycleA;
end;

end.
