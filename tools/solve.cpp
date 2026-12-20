#include <bits/stdc++.h>
using namespace std;
struct Cell{int8_t st=0; bool cw=false; double surf=0; int teeth=0;}; // st:0 empty 1 powered 2 target(unpowered) 3 blocked
struct Opt{string key; int rot,x,y; vector<array<int,3>> cells; int idx;}; // dx,dy,teeth -> abs x,y,teeth
struct Tgt{vector<pair<int,int>> cells; int teeth; bool cw; double vel, tol;};
int W,H; vector<Tgt> T; vector<array<array<int,16>,16>> distT; vector<Opt> opts; vector<string> keys; vector<int> limit0;
double tmax; chrono::steady_clock::time_point t0;
const int DX[4]={1,-1,0,0}, DY[4]={0,0,1,-1};
struct Grid{ Cell c[16][16]; };
vector<vector<double>> multCache; map<vector<int>,vector<double>> mc;
vector<pair<double,double>> compMult; // per key index: (B/A, A/B) or (0,0)
vector<double> products(const vector<int>& left){
  auto it=mc.find(left); if(it!=mc.end()) return it->second;
  vector<double> cur={1.0};
  for(size_t k=0;k<keys.size();k++){
    if(compMult[k].first==0) continue;
    for(int n=0;n<left[k];n++){
      vector<double> nx=cur;
      for(double p:cur){ nx.push_back(p*compMult[k].first); nx.push_back(p*compMult[k].second);} 
      sort(nx.begin(),nx.end()); nx.erase(unique(nx.begin(),nx.end(),[](double a,double b){return fabs(a-b)<1e-9;}),nx.end()); cur=nx;
    }
  }
  return mc[left]=cur;
}
struct Stop{}; struct Restart{}; long long nodes=0, budget=1LL<<60; mt19937 rng(12345); unsigned reqMask=~0u; bool randomize=false; bool progressFilter=false;
unordered_set<uint64_t> seen;
vector<int> placedIdx; vector<Opt*> sol;
bool unreached(const Grid&g,const Tgt&t){return g.c[t.cells[0].first][t.cells[0].second].st==2;}
bool applyOpt(const Grid&g, Opt&o, Grid&ng){
    struct Link{int t; bool cw; double surf;}; vector<Link> links;
    for(auto&c:o.cells) for(int d=0;d<4;d++){ int nx=c[0]+DX[d], ny=c[1]+DY[d]; if(nx<0||ny<0||nx>=W||ny>=H) continue; const Cell&n=g.c[nx][ny]; if(n.st==1) links.push_back({c[2],n.cw,n.surf}); }
    if(links.empty()) return false;
    bool cw2=!links[0].cw; double gear=links[0].surf/links[0].t;
    for(auto&l:links){ if(l.cw==cw2 || fabs(l.surf-gear*l.t)>1e-6) return false; }
    ng=g; for(auto&c:o.cells){ Cell&k=ng.c[c[0]][c[1]]; k.st=1;k.cw=cw2;k.teeth=c[2];k.surf=gear*c[2]; }
    for(auto&t:T){
      if(!unreached(g,t)) continue;
      vector<Cell> ls; set<pair<int,int>> own(t.cells.begin(),t.cells.end());
      for(auto&c:t.cells) for(int d=0;d<4;d++){ int nx=c.first+DX[d], ny=c.second+DY[d]; if(nx<0||ny<0||nx>=W||ny>=H||own.count({nx,ny})) continue; if(ng.c[nx][ny].st==1) ls.push_back(ng.c[nx][ny]); }
      if(ls.empty()) continue;
      bool tcw=!ls[0].cw; double tsp=ls[0].surf/t.teeth;
      if(tcw!=t.cw || fabs(tsp-t.vel)>t.tol) return false;
      for(auto&l:ls) if(l.cw==tcw || fabs(l.surf-tsp*t.teeth)>1e-6) return false;
      for(auto&c:t.cells){ Cell&k=ng.c[c.first][c.second]; k.st=1;k.cw=tcw;k.teeth=t.teeth;k.surf=tsp*t.teeth; }
    }
    return true;
}
bool rec(Grid&g, vector<int>&left, int limit, int placed, uint64_t hash){
  if(chrono::duration<double>(chrono::steady_clock::now()-t0).count()>tmax) throw Stop();
  if(++nodes>budget) throw Restart();
  vector<int> todo; for(int i=0;i<(int)T.size();i++) if(unreached(g,T[i]) && (reqMask>>i&1)) todo.push_back(i);
  if(todo.empty()) return true;
  if(placed>=limit) return false;
  if(!seen.insert(hash).second) return false;
  // ตัดกิ่งด้วยความเร็ว: เป้าหมายที่ยังไม่ถึงต้องมีความเร็วผิวที่ไปถึงได้จากชิ้นที่เหลือ
  auto pr=products(left); set<long long> surfs; vector<double> sv;
  for(int x=0;x<W;x++)for(int y=0;y<H;y++) if(g.c[x][y].st==1){ long long k=llround(g.c[x][y].surf*1000); if(surfs.insert(k).second) sv.push_back(g.c[x][y].surf);} 
  int remain=limit-placed;
  vector<pair<int,int>> pw; for(int x=0;x<W;x++)for(int y=0;y<H;y++) if(g.c[x][y].st==1) pw.push_back({x,y});
  for(int i:todo){
    bool ok=false; double want=T[i].vel*T[i].teeth, tol=T[i].tol*T[i].teeth+1e-6;
    for(double s:sv){ for(double p:pr) if(fabs(s*p-want)<=tol){ok=true;break;} if(ok)break; }
    if(!ok) return false;
    int md=1e9; for(auto&q:pw) md=min(md,distT[i][q.first][q.second]);
    if((md-1)>remain*3) return false;
  }
  struct Cand{int h; int oi; Grid ng; int key;};
  vector<Cand> cand;
  for(int oi=0;oi<(int)opts.size();oi++){
    Opt&o=opts[oi]; if(left[o.idx]<=0) continue;
    bool clash=false; for(auto&c:o.cells){ if(g.c[c[0]][c[1]].st!=0 && g.c[c[0]][c[1]].st!=0){clash=true;break;} }
    if(clash) continue;
    if(progressFilter){ bool touch=false; for(auto&c:o.cells){ for(int d=0;d<4;d++){int nx=c[0]+DX[d],ny=c[1]+DY[d]; if(nx>=0&&ny>=0&&nx<W&&ny<H&&g.c[nx][ny].st==1) touch=true;} } if(!touch) continue; bool prog=false; for(int i:todo){ int cur=1e9; for(auto&q:pw) cur=min(cur,distT[i][q.first][q.second]); int best=1e9; for(auto&c:o.cells) best=min(best,distT[i][c[0]][c[1]]); if(best<cur){prog=true;break;} } if(!prog) continue; }
    Grid ng; if(!applyOpt(g,o,ng)) continue;
    int h=0; vector<pair<int,int>> npw; for(int x=0;x<W;x++)for(int y=0;y<H;y++) if(ng.c[x][y].st==1) npw.push_back({x,y});
    for(int i:todo) if(unreached(ng,T[i])){ int md=1e9; for(auto&q:npw) md=min(md,distT[i][q.first][q.second]); h+=md; }
    cand.push_back({h,oi,ng,h*3+(randomize?(int)(rng()%5):0)});
  }
  stable_sort(cand.begin(),cand.end(),[](const Cand&a,const Cand&b){return a.key<b.key;});
  for(auto&c:cand){
    Opt&o=opts[c.oi]; left[o.idx]--; sol.push_back(&o);
    uint64_t nh=hash ^ (0x9E3779B97F4A7C15ULL*(uint64_t)(c.oi+1)*(uint64_t)(c.oi+7919));
    if(rec(c.ng,left,limit,placed+1,nh)) return true;
    sol.pop_back(); left[o.idx]++;
  }
  return false;
}
int main(int argc,char**argv){
  ifstream f(argv[1]); tmax=atof(argv[2]); int maxLimit=argc>3?atoi(argv[3]):99;
  int nb; f>>W>>H>>nb; Grid g; for(int i=0;i<nb;i++){int x,y;f>>x>>y; g.c[x][y].st=3;}
  int sx,sy,ss,scw; double sv; f>>sx>>sy>>ss>>scw>>sv;
  for(int dx=0;dx<ss;dx++)for(int dy=0;dy<ss;dy++){Cell&c=g.c[sx+dx][sy+dy];c.st=1;c.cw=scw;c.teeth=8*ss;c.surf=sv*8*ss;}
  int nt;f>>nt; for(int i=0;i<nt;i++){Tgt t;int x,y,s,cw;f>>x>>y>>s>>cw>>t.vel>>t.tol;t.cw=cw;t.teeth=8*s;for(int dx=0;dx<s;dx++)for(int dy=0;dy<s;dy++){t.cells.push_back({x+dx,y+dy});g.c[x+dx][y+dy].st=2;}T.push_back(t);}
  for(auto&t:T){ array<array<int,16>,16> d; for(auto&r:d) r.fill(1000); deque<pair<int,int>> q; for(auto&c:t.cells){d[c.first][c.second]=0;q.push_back(c);} while(!q.empty()){auto [x,y]=q.front();q.pop_front(); for(int k=0;k<4;k++){int nx=x+DX[k],ny=y+DY[k]; if(nx<0||ny<0||nx>=W||ny>=H||g.c[nx][ny].st==3||d[nx][ny]<1000)continue; d[nx][ny]=d[x][y]+1;q.push_back({nx,ny});}} distT.push_back(d);} 
  progressFilter=getenv("PROGRESS")!=nullptr;
  int nk;f>>nk; for(int i=0;i<nk;i++){string k;int n;f>>k>>n;keys.push_back(k);limit0.push_back(n);} 
  compMult.assign(keys.size(),{0,0});
  for(size_t k=0;k<keys.size();k++){
    vector<map<pair<int,int>,int>> vs; string key=keys[k];
    vector<vector<array<int,3>>> vars;
    if(key=="small") vars={{{0,0,8}}};
    else if(key=="medium") vars={{{0,0,16},{1,0,16},{0,1,16},{1,1,16}}};
    else if(key=="big"){ vector<array<int,3>> v; for(int a=0;a<3;a++)for(int b=0;b<3;b++)v.push_back({a,b,24}); vars={v}; }
    else { int a,b; sscanf(key.c_str(),"c%d_%d",&a,&b); compMult[k]={(double)b/a,(double)a/b}; vars={{{0,0,a},{1,0,b}},{{0,0,a},{0,1,b}},{{0,0,b},{1,0,a}},{{0,0,b},{0,1,a}}}; }
    for(int r=0;r<(int)vars.size();r++) for(int x=0;x<W;x++)for(int y=0;y<H;y++){
      Opt o; o.key=key;o.rot=r;o.x=x;o.y=y;o.idx=k; bool ok=true;
      for(auto&c:vars[r]){int ax=x+c[0],ay=y+c[1]; if(ax>=W||ay>=H||g.c[ax][ay].st!=0){ok=false;break;} o.cells.push_back({ax,ay,c[2]});}
      if(ok) opts.push_back(o);
    }
  }
  if(getenv("INV")){ string inv=getenv("INV"); for(size_t kk=0;kk<keys.size();kk++){ size_t p=inv.find(keys[kk]+"="); limit0[kk]=0; while(p!=string::npos){ if(p==0||inv[p-1]==','){ limit0[kk]=atoi(inv.c_str()+p+keys[kk].size()+1); break;} p=inv.find(keys[kk]+"=",p+1);} } }
  if(getenv("MASK")) reqMask=atoi(getenv("MASK"));
  if(getenv("SEED")) rng.seed(atoi(getenv("SEED")));
  Grid g0=g; vector<string> initOut;
  if(getenv("INIT")){ ifstream fi(getenv("INIT")); string k; int r,x,y; while(fi>>k>>r>>x>>y){ bool found=false; for(auto&o:opts) if(o.key==k&&o.rot==r&&o.x==x&&o.y==y){ Grid ng; if(!applyOpt(g,o,ng)){ printf("INITFAIL\n"); return 3;} g=ng; for(size_t kk=0;kk<keys.size();kk++) if(keys[kk]==k) limit0[kk]--; found=true; break;} if(!found){printf("INITFAIL\n");return 3;} } }
  int total=0; for(int n:limit0) total+=n; t0=chrono::steady_clock::now();
  if(argc>5){ randomize=true; int limit=min(total,maxLimit); long long b=atoll(argv[5]);
    try{ for(int att=0;;att++){ seen.clear(); sol.clear(); nodes=0; budget=b; vector<int> left=limit0; Grid gg=g;
      try{ if(rec(gg,left,limit,0,0)){ printf("OK %d (attempt %d)\n",(int)sol.size(),att); for(auto*o:sol) printf("%s %d %d %d\n",o->key.c_str(),o->rot,o->x,o->y); return 0; } }catch(Restart&){} } }catch(Stop&){ printf("TIMEOUT\n"); return 1; } }
  try{
    int startLimit=argc>4?atoi(argv[4]):2; for(int limit=startLimit;limit<=min(total,maxLimit);limit++){
      seen.clear(); sol.clear(); vector<int> left=limit0; Grid gg=g;
      if(rec(gg,left,limit,0,0)){ printf("OK %d\n",(int)sol.size()); for(auto*o:sol) printf("%s %d %d %d\n",o->key.c_str(),o->rot,o->x,o->y); return 0; }
      fprintf(stderr,"limit %d done %.1fs\n",limit,chrono::duration<double>(chrono::steady_clock::now()-t0).count());
    }
  }catch(Stop&){ printf("TIMEOUT\n"); return 1; }
  printf("NONE\n"); return 2;
}
