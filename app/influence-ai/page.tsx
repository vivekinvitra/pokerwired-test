import React, { useState, useRef, useEffect, useCallback } from 'react';
import {
  Camera, Video, Film, RotateCcw, Zap, ZapOff, Copy, Share2,
  Check, ChevronRight, ChevronLeft, Sparkles, Play, Square,
  RefreshCw, Download, AlertCircle,
} from 'lucide-react';
import {
  generatePosts, getMockPosts,
  type GeneratedPost, type PlatformId, type CaptureMode,
  PLATFORM_META,
} from '../../services/AnthropicService';

// ─── Types ────────────────────────────────────────────────────────────────────
type Step = 'capture' | 'preview' | 'platforms' | 'generating' | 'results';

const PLATFORMS: PlatformId[] = ['instagram', 'youtube', 'x'];

const CAPTURE_MODES: { id: CaptureMode; label: string; icon: React.ReactNode; maxSec?: number }[] = [
  { id: 'photo', label: 'Photo', icon: <Camera className="w-4 h-4" /> },
  { id: 'video', label: 'Video', icon: <Video className="w-4 h-4" />, maxSec: 60 },
  { id: 'reel',  label: 'Reel',  icon: <Film className="w-4 h-4" />, maxSec: 30 },
];

const GENERATING_TIPS = [
  'Analysing your content…',
  'Crafting the perfect hook…',
  'Researching trending hashtags…',
  'Tailoring tone per platform…',
  'Optimising for the algorithm…',
  'Adding your influencer touch…',
  'Almost ready to go viral…',
];

// ─── Helpers ──────────────────────────────────────────────────────────────────
function formatTime(sec: number) {
  return `${String(Math.floor(sec / 60)).padStart(2, '0')}:${String(Math.floor(sec % 60)).padStart(2, '0')}`;
}

function captureFrameFromVideo(videoEl: HTMLVideoElement): string {
  const canvas = document.createElement('canvas');
  canvas.width = videoEl.videoWidth || 640;
  canvas.height = videoEl.videoHeight || 480;
  canvas.getContext('2d')!.drawImage(videoEl, 0, 0);
  return canvas.toDataURL('image/jpeg', 0.9);
}

// ─── Sub-components ───────────────────────────────────────────────────────────

/** Live webcam preview + capture controls */
function CaptureStep({
  onCapture,
}: {
  onCapture: (dataUrl: string | null, mode: CaptureMode) => void;
}) {
  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const recorderRef = useRef<MediaRecorder | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const timerRef = useRef<ReturnType<typeof setInterval> | null>(null);

  const [mode, setMode] = useState<CaptureMode>('photo');
  const [isRecording, setIsRecording] = useState(false);
  const [elapsed, setElapsed] = useState(0);
  const [flash, setFlash] = useState(false);
  const [camError, setCamError] = useState<string | null>(null);
  const [facingFront, setFacingFront] = useState(true);
  const [permDenied, setPermDenied] = useState(false);

  const maxSec = CAPTURE_MODES.find((m) => m.id === mode)?.maxSec ?? 0;

  const startCamera = useCallback(async () => {
    streamRef.current?.getTracks().forEach((t) => t.stop());
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: facingFront ? 'user' : 'environment', width: { ideal: 1280 }, height: { ideal: 720 } },
        audio: mode !== 'photo',
      });
      streamRef.current = stream;
      if (videoRef.current) {
        videoRef.current.srcObject = stream;
        videoRef.current.play().catch(() => {});
      }
      setCamError(null);
    } catch (e: unknown) {
      const msg = (e as Error).message ?? String(e);
      if (msg.includes('Permission') || msg.includes('NotAllowed')) {
        setPermDenied(true);
      } else {
        setCamError(msg);
      }
    }
  }, [facingFront, mode]);

  useEffect(() => {
    startCamera();
    return () => {
      streamRef.current?.getTracks().forEach((t) => t.stop());
      if (timerRef.current) clearInterval(timerRef.current);
    };
  }, [startCamera]);

  // Stop recording when maxSec hit
  useEffect(() => {
    if (isRecording && maxSec && elapsed >= maxSec) stopRecording();
  }, [elapsed, isRecording, maxSec]);

  function takePhoto() {
    if (!videoRef.current) return;
    setFlash(true);
    setTimeout(() => setFlash(false), 200);
    const dataUrl = captureFrameFromVideo(videoRef.current);
    onCapture(dataUrl, 'photo');
  }

  function startRecording() {
    if (!streamRef.current) return;
    chunksRef.current = [];
    const mr = new MediaRecorder(streamRef.current, { mimeType: 'video/webm' });
    mr.ondataavailable = (e) => { if (e.data.size) chunksRef.current.push(e.data); };
    mr.onstop = () => {
      // For web demo we capture a still frame as the "thumbnail" for AI analysis
      const thumb = videoRef.current ? captureFrameFromVideo(videoRef.current) : null;
      onCapture(thumb, mode);
    };
    mr.start(100);
    recorderRef.current = mr;
    setIsRecording(true);
    setElapsed(0);
    timerRef.current = setInterval(() => setElapsed((s) => s + 1), 1000);
  }

  function stopRecording() {
    if (timerRef.current) { clearInterval(timerRef.current); timerRef.current = null; }
    recorderRef.current?.stop();
    setIsRecording(false);
    setElapsed(0);
  }

  function handleCaptureBtn() {
    if (mode === 'photo') { takePhoto(); return; }
    isRecording ? stopRecording() : startRecording();
  }

  if (permDenied) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[60vh] gap-4 text-center px-6">
        <div className="w-20 h-20 rounded-full bg-red-500/10 flex items-center justify-center">
          <AlertCircle className="w-10 h-10 text-red-400" />
        </div>
        <h2 className="text-2xl font-bold text-white">Camera Access Required</h2>
        <p className="text-slate-400 max-w-sm">Allow camera access in your browser to capture content, or use the demo mode below.</p>
        <button
          onClick={() => onCapture(null, 'photo')}
          className="mt-2 px-8 py-3 bg-gradient-to-r from-amber-400 to-orange-500 text-black font-bold rounded-full shadow-lg hover:opacity-90 transition"
        >
          Continue with Demo (No Camera)
        </button>
      </div>
    );
  }

  return (
    <div className="flex flex-col items-center gap-4">
      {/* Mode tabs */}
      <div className="flex gap-1 bg-white/5 rounded-full p-1">
        {CAPTURE_MODES.map((m) => (
          <button
            key={m.id}
            onClick={() => { if (!isRecording) setMode(m.id); }}
            className={`flex items-center gap-2 px-5 py-2 rounded-full text-sm font-semibold transition-all ${
              mode === m.id
                ? 'bg-gradient-to-r from-amber-400 to-orange-500 text-black shadow'
                : 'text-slate-400 hover:text-white'
            }`}
          >
            {m.icon} {m.label}
          </button>
        ))}
      </div>

      {/* Viewfinder */}
      <div className="relative w-full max-w-md aspect-[9/16] rounded-3xl overflow-hidden bg-black shadow-2xl ring-1 ring-white/10">
        <video
          ref={videoRef}
          autoPlay
          muted
          playsInline
          className={`w-full h-full object-cover ${facingFront ? 'scale-x-[-1]' : ''}`}
        />

        {/* Flash overlay */}
        {flash && <div className="absolute inset-0 bg-white animate-ping" style={{ animationDuration: '0.15s', animationIterationCount: 1 }} />}

        {/* Recording timer */}
        {isRecording && (
          <div className="absolute top-4 left-1/2 -translate-x-1/2 flex items-center gap-2 bg-black/60 backdrop-blur px-4 py-1.5 rounded-full">
            <span className="w-2 h-2 rounded-full bg-red-500 animate-pulse" />
            <span className="text-white text-sm font-mono">{formatTime(elapsed)}{maxSec ? ` / ${formatTime(maxSec)}` : ''}</span>
          </div>
        )}

        {/* Recording progress bar */}
        {isRecording && maxSec > 0 && (
          <div className="absolute bottom-0 left-0 h-1 bg-red-500 transition-all" style={{ width: `${(elapsed / maxSec) * 100}%` }} />
        )}

        {/* Grid overlay */}
        <div className="absolute inset-0 grid grid-cols-3 grid-rows-3 pointer-events-none">
          {[...Array(9)].map((_, i) => (
            <div key={i} className="border border-white/10" />
          ))}
        </div>

        {camError && (
          <div className="absolute inset-0 flex items-center justify-center bg-black/80 text-slate-400 text-sm px-4 text-center">{camError}</div>
        )}
      </div>

      {/* Controls */}
      <div className="flex items-center gap-8 mt-2">
        {/* Flip camera */}
        <button
          onClick={() => setFacingFront((v) => !v)}
          className="w-12 h-12 rounded-full bg-white/10 flex items-center justify-center text-white hover:bg-white/20 transition"
          title="Flip camera"
        >
          <RefreshCw className="w-5 h-5" />
        </button>

        {/* Capture button */}
        <button
          onClick={handleCaptureBtn}
          className="relative w-20 h-20 rounded-full flex items-center justify-center"
        >
          <span className="absolute inset-0 rounded-full border-4 border-white" />
          {mode === 'photo' ? (
            <span className="w-14 h-14 rounded-full bg-white" />
          ) : (
            <span
              className={`transition-all duration-200 ${
                isRecording
                  ? 'w-8 h-8 rounded-md bg-red-500'
                  : 'w-14 h-14 rounded-full bg-red-500'
              }`}
            />
          )}
        </button>

        {/* Demo/skip button */}
        <button
          onClick={() => onCapture(null, mode)}
          className="w-12 h-12 rounded-full bg-white/10 flex items-center justify-center text-white hover:bg-white/20 transition text-xs font-bold"
          title="Skip (demo mode)"
        >
          AI
        </button>
      </div>
      <p className="text-slate-500 text-xs mt-1">
        {mode === 'photo' ? 'Tap the button to take a photo' : isRecording ? 'Tap to stop recording' : `Tap to start recording${maxSec ? ` (max ${maxSec}s)` : ''}`}
      </p>
    </div>
  );
}

/** Preview captured image */
function PreviewStep({
  dataUrl,
  mode,
  onRetake,
  onContinue,
}: {
  dataUrl: string | null;
  mode: CaptureMode;
  onRetake: () => void;
  onContinue: () => void;
}) {
  return (
    <div className="flex flex-col items-center gap-6">
      <div className="relative w-full max-w-md rounded-3xl overflow-hidden bg-slate-900 ring-1 ring-white/10 shadow-2xl">
        {dataUrl ? (
          <img src={dataUrl} alt="Captured" className="w-full object-cover" />
        ) : (
          <div className="aspect-[9/16] flex flex-col items-center justify-center gap-3 text-slate-500">
            <Sparkles className="w-12 h-12 text-amber-400/50" />
            <p className="font-medium text-slate-400">Demo Mode</p>
            <p className="text-xs text-center px-6">No image captured — AI will generate example posts using its knowledge.</p>
          </div>
        )}
        <div className="absolute top-3 right-3 bg-black/60 backdrop-blur text-xs font-bold text-white px-3 py-1 rounded-full uppercase tracking-wide">
          {mode}
        </div>
      </div>

      <div className="flex gap-3 w-full max-w-md">
        <button
          onClick={onRetake}
          className="flex-1 flex items-center justify-center gap-2 py-4 rounded-2xl bg-white/8 text-white font-semibold hover:bg-white/12 transition border border-white/10"
        >
          <RotateCcw className="w-4 h-4" /> Retake
        </button>
        <button
          onClick={onContinue}
          className="flex-1 flex items-center justify-center gap-2 py-4 rounded-2xl bg-gradient-to-r from-amber-400 to-orange-500 text-black font-bold hover:opacity-90 transition shadow-lg"
        >
          <Sparkles className="w-4 h-4" /> Generate Post
        </button>
      </div>
    </div>
  );
}

/** Platform selection */
function PlatformStep({
  selected,
  onToggle,
  onBack,
  onGenerate,
}: {
  selected: Set<PlatformId>;
  onToggle: (p: PlatformId) => void;
  onBack: () => void;
  onGenerate: () => void;
}) {
  return (
    <div className="flex flex-col gap-6 max-w-md mx-auto w-full">
      <div>
        <h2 className="text-2xl font-bold text-white mb-1">Choose Platforms</h2>
        <p className="text-slate-400 text-sm">Select where you want to post. We'll craft the perfect content for each.</p>
      </div>

      <div className="flex flex-col gap-3">
        {PLATFORMS.map((pid) => {
          const meta = PLATFORM_META[pid];
          const isSel = selected.has(pid);
          return (
            <button
              key={pid}
              onClick={() => onToggle(pid)}
              className={`flex items-center gap-4 p-5 rounded-2xl border transition-all text-left ${
                isSel
                  ? 'bg-white/8 border-amber-400/60 shadow-lg shadow-amber-400/5'
                  : 'bg-white/3 border-white/8 hover:border-white/20'
              }`}
            >
              <span className="text-2xl">{meta.icon}</span>
              <div className="flex-1">
                <p className="font-bold text-white">{meta.label}</p>
                <p className="text-xs text-slate-400 mt-0.5">
                  {pid === 'instagram' && 'Caption · 25-28 hashtags · CTA'}
                  {pid === 'youtube'   && 'Title · Description · SEO tags'}
                  {pid === 'x'         && 'Tweet · 240 chars · trending tags'}
                </p>
              </div>
              <div className={`w-6 h-6 rounded-full border-2 flex items-center justify-center transition-all ${
                isSel ? 'border-amber-400 bg-amber-400' : 'border-white/30'
              }`}>
                {isSel && <Check className="w-3.5 h-3.5 text-black" />}
              </div>
            </button>
          );
        })}
      </div>

      <div className="flex gap-3">
        <button
          onClick={onBack}
          className="w-12 h-14 rounded-2xl bg-white/8 flex items-center justify-center text-white hover:bg-white/12 transition"
        >
          <ChevronLeft className="w-5 h-5" />
        </button>
        <button
          onClick={onGenerate}
          disabled={selected.size === 0}
          className="flex-1 flex items-center justify-center gap-2 py-4 rounded-2xl bg-gradient-to-r from-amber-400 to-orange-500 text-black font-bold text-lg hover:opacity-90 transition shadow-xl disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <Sparkles className="w-5 h-5" /> Generate {selected.size} Post{selected.size !== 1 ? 's' : ''}
        </button>
      </div>
    </div>
  );
}

/** Animated generating screen */
function GeneratingStep() {
  const [tipIdx, setTipIdx] = useState(0);
  const [pulse, setPulse] = useState(false);

  useEffect(() => {
    const t = setInterval(() => setTipIdx((i) => (i + 1) % GENERATING_TIPS.length), 1800);
    const p = setInterval(() => setPulse((v) => !v), 900);
    return () => { clearInterval(t); clearInterval(p); };
  }, []);

  return (
    <div className="flex flex-col items-center justify-center min-h-[60vh] gap-8 text-center">
      {/* Pulsing logo */}
      <div className="relative">
        {[0, 1, 2].map((i) => (
          <div
            key={i}
            className="absolute inset-0 rounded-full border border-amber-400/20 transition-all duration-1000"
            style={{
              transform: `scale(${1 + i * 0.25 + (pulse ? 0.05 : 0)})`,
              opacity: 0.6 - i * 0.15,
              transitionDelay: `${i * 150}ms`,
            }}
          />
        ))}
        <div className="relative w-24 h-24 rounded-full bg-gradient-to-br from-amber-400 to-orange-500 flex items-center justify-center shadow-2xl shadow-amber-400/30">
          <Sparkles className="w-12 h-12 text-black" />
        </div>
      </div>

      <div>
        <h2 className="text-3xl font-bold text-white mb-2">InfluenceAI</h2>
        <p className="text-slate-400 text-sm">Crafting your viral posts…</p>
      </div>

      {/* Tip rotator */}
      <div className="h-8 flex items-center">
        <p key={tipIdx} className="text-amber-400 font-medium animate-pulse">
          {GENERATING_TIPS[tipIdx]}
        </p>
      </div>

      {/* Platform indicators */}
      <div className="flex gap-6">
        {PLATFORMS.map((pid, i) => (
          <div key={pid} className="flex flex-col items-center gap-1">
            <div
              className="w-10 h-10 rounded-full bg-white/5 flex items-center justify-center text-lg"
              style={{ animationDelay: `${i * 200}ms` }}
            >
              {PLATFORM_META[pid].icon}
            </div>
            <span className="text-xs text-slate-500">{PLATFORM_META[pid].label.split(' ')[0]}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

/** Hashtag chip */
function HashChip({ tag, color }: { tag: string; color: string }) {
  return (
    <span
      className="text-xs font-medium px-2.5 py-1 rounded-full"
      style={{ color, background: color + '22' }}
    >
      #{tag}
    </span>
  );
}

/** Copy button with feedback */
function CopyButton({ text, className }: { text: string; className?: string }) {
  const [copied, setCopied] = useState(false);
  function copy() {
    navigator.clipboard.writeText(text).catch(() => {});
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  }
  return (
    <button
      onClick={copy}
      className={`flex items-center gap-1.5 text-sm font-semibold transition-all ${className}`}
    >
      {copied ? <Check className="w-4 h-4" /> : <Copy className="w-4 h-4" />}
      {copied ? 'Copied!' : 'Copy'}
    </button>
  );
}

/** Single platform post card */
function PostCard({ post }: { post: GeneratedPost }) {
  const meta = PLATFORM_META[post.platform];
  const fullText = buildFullText(post);

  return (
    <div className="rounded-3xl bg-white/5 border border-white/8 overflow-hidden">
      {/* Card header */}
      <div className="px-5 py-4 border-b border-white/8 flex items-center justify-between" style={{ borderLeftWidth: 3, borderLeftColor: meta.color }}>
        <div className="flex items-center gap-3">
          <span className="text-2xl">{meta.icon}</span>
          <div>
            <p className="font-bold text-white">{meta.label}</p>
            <p className="text-xs text-slate-400">AI-Generated • Expert Level</p>
          </div>
        </div>
        <div className="flex gap-2">
          <CopyButton text={fullText} className="px-3 py-1.5 bg-white/8 rounded-xl text-slate-300 hover:text-white hover:bg-white/12" />
        </div>
      </div>

      <div className="p-5 flex flex-col gap-4">
        {/* YouTube title */}
        {post.title && (
          <div>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-widest mb-2">Video Title</p>
            <p className="text-white font-bold text-lg leading-snug">{post.title}</p>
          </div>
        )}

        {/* Caption / Description */}
        <div>
          <div className="flex items-center justify-between mb-2">
            <p className="text-xs font-bold text-slate-500 uppercase tracking-widest">
              {post.platform === 'youtube' ? 'Description' : post.platform === 'x' ? 'Tweet' : 'Caption'}
            </p>
            {post.platform === 'x' && (
              <span className={`text-xs font-mono ${post.caption.length > 280 ? 'text-red-400' : 'text-slate-500'}`}>
                {post.caption.length}/280
              </span>
            )}
          </div>
          <p className="text-slate-200 text-sm leading-relaxed whitespace-pre-line">
            {post.description ?? post.caption}
          </p>
        </div>

        {/* CTA */}
        {post.callToAction && (
          <div className="rounded-xl px-4 py-3" style={{ background: meta.color + '15', borderLeft: `3px solid ${meta.color}` }}>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-widest mb-1">Call to Action</p>
            <p className="text-sm font-semibold" style={{ color: meta.color }}>{post.callToAction}</p>
          </div>
        )}

        {/* Hashtags */}
        {post.hashtags.length > 0 && (
          <div>
            <p className="text-xs font-bold text-slate-500 uppercase tracking-widest mb-2">
              Hashtags ({post.hashtags.length})
            </p>
            <div className="flex flex-wrap gap-1.5">
              {post.hashtags.map((tag) => (
                <HashChip key={tag} tag={tag} color={meta.color} />
              ))}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}

function buildFullText(post: GeneratedPost): string {
  if (post.platform === 'youtube') {
    return [
      post.title ? `TITLE:\n${post.title}` : '',
      `DESCRIPTION:\n${post.description ?? post.caption}`,
      post.callToAction,
      `TAGS:\n${post.hashtags.map((t) => `#${t}`).join(' ')}`,
    ].filter(Boolean).join('\n\n');
  }
  return [
    post.caption,
    post.callToAction,
    post.hashtags.map((t) => `#${t}`).join(' '),
  ].filter(Boolean).join('\n\n');
}

/** Results view */
function ResultsStep({
  posts,
  onReset,
}: {
  posts: GeneratedPost[];
  onReset: () => void;
}) {
  const [activeIdx, setActiveIdx] = useState(0);

  return (
    <div className="flex flex-col gap-6 max-w-xl mx-auto w-full">
      {/* Hero */}
      <div className="text-center">
        <div className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-amber-400/10 border border-amber-400/30 mb-3">
          <Sparkles className="w-4 h-4 text-amber-400" />
          <span className="text-amber-400 text-sm font-bold">{posts.length} Posts Generated</span>
        </div>
        <h2 className="text-2xl font-bold text-white">Your Viral Posts Are Ready</h2>
        <p className="text-slate-400 text-sm mt-1">Copy, edit, and post to each platform.</p>
      </div>

      {/* Platform tabs */}
      <div className="flex gap-2 overflow-x-auto pb-1 scrollbar-none">
        {posts.map((post, i) => {
          const meta = PLATFORM_META[post.platform];
          return (
            <button
              key={post.platform}
              onClick={() => setActiveIdx(i)}
              className={`flex items-center gap-2 px-4 py-2 rounded-full text-sm font-semibold whitespace-nowrap transition-all ${
                i === activeIdx
                  ? 'text-black shadow-lg'
                  : 'bg-white/8 text-slate-400 hover:text-white'
              }`}
              style={i === activeIdx ? { background: `linear-gradient(to right, ${meta.color}, ${meta.color}cc)` } : {}}
            >
              {meta.icon} {meta.label.split(' ')[0]}
            </button>
          );
        })}
      </div>

      {/* Active card */}
      {posts[activeIdx] && <PostCard key={posts[activeIdx].platform} post={posts[activeIdx]} />}

      {/* Copy all for active platform */}
      <div className="flex gap-3">
        <button
          onClick={onReset}
          className="flex-1 flex items-center justify-center gap-2 py-4 rounded-2xl bg-white/8 text-white font-semibold hover:bg-white/12 transition border border-white/10"
        >
          <Camera className="w-4 h-4" /> New Post
        </button>
        {posts[activeIdx] && (
          <button
            onClick={() => navigator.share?.({ text: buildFullText(posts[activeIdx]) }).catch(() => {})}
            className="flex-1 flex items-center justify-center gap-2 py-4 rounded-2xl bg-gradient-to-r from-amber-400 to-orange-500 text-black font-bold hover:opacity-90 transition shadow-lg"
          >
            <Share2 className="w-4 h-4" /> Share
          </button>
        )}
      </div>
    </div>
  );
}

// ─── Main Page ─────────────────────────────────────────────────────────────────
export default function InfluenceAIPage() {
  const [step, setStep] = useState<Step>('capture');
  const [capturedDataUrl, setCapturedDataUrl] = useState<string | null>(null);
  const [captureMode, setCaptureMode] = useState<CaptureMode>('photo');
  const [selectedPlatforms, setSelectedPlatforms] = useState<Set<PlatformId>>(new Set(['instagram', 'x']));
  const [posts, setPosts] = useState<GeneratedPost[]>([]);
  const [error, setError] = useState<string | null>(null);

  // API key from env (configure in .env as VITE_ANTHROPIC_API_KEY or ANTHROPIC_API_KEY)
  const apiKey: string = (process.env as Record<string, string>).ANTHROPIC_API_KEY ?? '';

  function handleCapture(dataUrl: string | null, mode: CaptureMode) {
    setCapturedDataUrl(dataUrl);
    setCaptureMode(mode);
    setStep('preview');
  }

  function togglePlatform(pid: PlatformId) {
    setSelectedPlatforms((prev) => {
      const next = new Set(prev);
      if (next.has(pid)) { if (next.size > 1) next.delete(pid); }
      else next.add(pid);
      return next;
    });
  }

  async function handleGenerate() {
    setStep('generating');
    setError(null);
    try {
      const platforms = PLATFORMS.filter((p) => selectedPlatforms.has(p));
      let result: GeneratedPost[];
      if (apiKey) {
        result = await generatePosts(capturedDataUrl, platforms, captureMode, apiKey);
      } else {
        // Use mock data if no API key configured
        await new Promise((r) => setTimeout(r, 3000));
        result = getMockPosts(platforms);
      }
      setPosts(result);
      setStep('results');
    } catch (e: unknown) {
      setError((e as Error).message ?? 'Unknown error');
      setStep('platforms');
    }
  }

  function handleReset() {
    setCapturedDataUrl(null);
    setPosts([]);
    setError(null);
    setStep('capture');
  }

  // Step indicator labels
  const STEPS: Step[] = ['capture', 'preview', 'platforms', 'generating', 'results'];
  const stepIdx = STEPS.indexOf(step);

  return (
    <div className="min-h-[80vh] text-white">
      {/* Page header */}
      <div className="text-center mb-8">
        <div className="inline-flex items-center gap-2 px-4 py-1.5 rounded-full bg-amber-400/10 border border-amber-400/30 mb-4">
          <Sparkles className="w-4 h-4 text-amber-400" />
          <span className="text-amber-400 text-xs font-bold uppercase tracking-widest">AI Social Post Generator</span>
        </div>
        <h1 className="text-4xl md:text-5xl font-extrabold tracking-tight bg-gradient-to-r from-amber-400 via-orange-400 to-rose-400 bg-clip-text text-transparent">
          InfluenceAI
        </h1>
        <p className="text-slate-400 mt-2 text-sm md:text-base max-w-md mx-auto">
          Capture → AI analyses → Viral posts for Instagram, YouTube & X — crafted by a 10-year expert.
        </p>

        {!apiKey && (
          <div className="mt-3 inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-sky-500/10 border border-sky-500/30 text-sky-400 text-xs font-medium">
            <AlertCircle className="w-3.5 h-3.5" />
            Demo mode — add <code className="font-mono bg-sky-500/10 px-1 rounded">ANTHROPIC_API_KEY</code> to .env for live AI generation
          </div>
        )}
      </div>

      {/* Step progress dots (hide on generating / results) */}
      {step !== 'generating' && step !== 'results' && (
        <div className="flex justify-center gap-2 mb-8">
          {(['capture', 'preview', 'platforms'] as Step[]).map((s, i) => (
            <div
              key={s}
              className={`h-1.5 rounded-full transition-all duration-300 ${
                i <= stepIdx ? 'bg-amber-400 w-8' : 'bg-white/15 w-4'
              }`}
            />
          ))}
        </div>
      )}

      {/* Error banner */}
      {error && (
        <div className="max-w-md mx-auto mb-6 flex items-start gap-3 bg-red-500/10 border border-red-500/30 rounded-2xl p-4">
          <AlertCircle className="w-5 h-5 text-red-400 flex-shrink-0 mt-0.5" />
          <div>
            <p className="text-red-300 font-semibold text-sm">Generation Failed</p>
            <p className="text-red-400/80 text-xs mt-0.5">{error}</p>
          </div>
        </div>
      )}

      {/* Main content */}
      <div className="max-w-lg mx-auto">
        {step === 'capture' && <CaptureStep onCapture={handleCapture} />}
        {step === 'preview' && (
          <PreviewStep
            dataUrl={capturedDataUrl}
            mode={captureMode}
            onRetake={handleReset}
            onContinue={() => setStep('platforms')}
          />
        )}
        {step === 'platforms' && (
          <PlatformStep
            selected={selectedPlatforms}
            onToggle={togglePlatform}
            onBack={() => setStep('preview')}
            onGenerate={handleGenerate}
          />
        )}
        {step === 'generating' && <GeneratingStep />}
        {step === 'results' && <ResultsStep posts={posts} onReset={handleReset} />}
      </div>
    </div>
  );
}
