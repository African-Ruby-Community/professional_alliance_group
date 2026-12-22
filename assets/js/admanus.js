(function () {
  'use strict';

  var root = document.documentElement;
  root.classList.add('js');

  /* Menu on small screens */
  var menuButton = document.querySelector('.menu-button');
  var nav = document.getElementById('site-nav');

  function setMenu(open) {
    nav.classList.toggle('is-open', open);
    menuButton.setAttribute('aria-expanded', String(open));
    menuButton.textContent = open ? menuButton.dataset.close : menuButton.dataset.open;
  }

  menuButton.addEventListener('click', function () {
    setMenu(!nav.classList.contains('is-open'));
  });
  document.addEventListener('keydown', function (event) {
    if (event.key === 'Escape' && nav.classList.contains('is-open')) {
      setMenu(false);
      menuButton.focus();
    }
  });

  /* Expanding panels. On small screens CSS shows every panel open, so the buttons are taken out of the tab order. */
  var pillars = Array.from(document.querySelectorAll('.pillar'));
  var stacked = window.matchMedia('(max-width: 860px)');

  function syncPillars() {
    pillars.forEach(function (pillar) {
      var button = pillar.querySelector('button');
      button.tabIndex = stacked.matches ? -1 : 0;
      button.setAttribute('aria-expanded', String(stacked.matches || pillar.classList.contains('is-open')));
    });
  }

  function openPillar(selected) {
    pillars.forEach(function (pillar) {
      pillar.classList.toggle('is-open', pillar === selected);
    });
    syncPillars();
  }

  pillars.forEach(function (pillar) {
    pillar.querySelector('button').addEventListener('click', function () { openPillar(pillar); });
    pillar.addEventListener('pointerenter', function (event) {
      if (event.pointerType === 'mouse') openPillar(pillar);
    });
  });
  stacked.addEventListener('change', syncPillars);
  syncPillars();

  /* Motion. Without GSAP, or with reduced motion on, every page is complete and still. */
  if (!window.gsap || !window.ScrollTrigger || !window.SplitText) return;
  gsap.registerPlugin(ScrollTrigger, SplitText);

  var still = window.matchMedia('(prefers-reduced-motion: reduce)');
  if (still.matches) return;

  /* Each part of the mark arrives from its own direction, then locks into the others. */
  var origins = {
    '.mark-top': { x: 60, y: -620, rotation: 24 },
    '.mark-left': { x: -620, y: 260, rotation: -30 },
    '.mark-right': { x: 560, y: 300, rotation: 30 }
  };

  function assemble(mark, timeline, options) {
    Object.keys(origins).forEach(function (part, index) {
      timeline.from(mark.querySelector(part), Object.assign({ transformOrigin: '50% 50%' }, origins[part], options), index * 0.12);
    });
  }

  var heroMark = document.querySelector('.hero-mark');
  if (heroMark) {
    assemble(heroMark, gsap.timeline(), { duration: 1.5, ease: 'expo.out' });
    gsap.to(heroMark, {
      rotation: 60,
      scale: 0.86,
      ease: 'none',
      scrollTrigger: { trigger: '.hero', start: 'top top+=76', end: 'bottom top', scrub: 0.6 }
    });
  }

  var footerMark = document.querySelector('.footer-mark .mark');
  assemble(footerMark, gsap.timeline({
    scrollTrigger: { trigger: '.site-footer', start: 'top 75%', end: 'bottom bottom', scrub: 0.6 }
  }), { duration: 1, ease: 'power2.out' });

  /* The photo opens out of a triangle. */
  gsap.utils.toArray('.opening-frame').forEach(function (frame) {
    gsap.fromTo(frame,
      { clipPath: 'polygon(50% 8%, 50% 8%, 76% 100%, 24% 100%)' },
      {
        clipPath: 'polygon(0% 0%, 100% 0%, 100% 100%, 0% 100%)',
        ease: 'none',
        scrollTrigger: { trigger: frame, start: 'top 85%', end: 'top 12%', scrub: 0.4 }
      });
  });

  /* The dark section's sloped edge levels out as it rises. */
  gsap.utils.toArray('[data-slope]').forEach(function (section) {
    gsap.fromTo(section,
      { clipPath: 'polygon(0% 14vw, 100% 0vw, 100% 100%, 0% 100%)' },
      {
        clipPath: 'polygon(0% 0vw, 100% 0vw, 100% 100%, 0% 100%)',
        ease: 'none',
        scrollTrigger: { trigger: section, start: 'top bottom', end: 'top 10%', scrub: true }
      });
  });

  /* Collaborators come together. */
  gsap.utils.toArray('.pairing .collaborators').forEach(function (group) {
    var people = group.querySelectorAll('li');
    gsap.from(people, {
      x: function (index) { return (index - (people.length - 1) / 2) * 140; },
      ease: 'power2.out',
      scrollTrigger: { trigger: group, start: 'top 90%', end: 'top 45%', scrub: 0.5 }
    });
  });

  /* Text is split once the font is ready, so that lines break in the right places. */
  var h1 = document.querySelector('.hero h1');
  if (h1) gsap.set(h1, { autoAlpha: 0 });

  var fontWait = new Promise(function (resolve) { setTimeout(resolve, 1200); });
  Promise.race([document.fonts.ready, fontWait]).then(function () {
    if (h1) {
      gsap.set(h1, { autoAlpha: 1 });
      SplitText.create(h1, {
        type: 'lines',
        mask: 'lines',
        linesClass: 'split-line',
        autoSplit: true,
        onSplit: function (split) {
          return gsap.from(split.lines, { yPercent: 170, duration: 1.1, stagger: 0.1, ease: 'expo.out' });
        }
      });
    }

    gsap.utils.toArray('[data-lines]').forEach(function (heading) {
      SplitText.create(heading, {
        type: 'lines',
        mask: 'lines',
        linesClass: 'split-line',
        autoSplit: true,
        onSplit: function (split) {
          return gsap.from(split.lines, {
            yPercent: 170,
            duration: 0.9,
            stagger: 0.08,
            ease: 'expo.out',
            scrollTrigger: { trigger: heading, start: 'top 88%', once: true }
          });
        }
      });
    });

    gsap.utils.toArray('[data-words]').forEach(function (text) {
      var split = SplitText.create(text, { type: 'words' });
      gsap.from(split.words, {
        opacity: 0.16,
        stagger: 0.1,
        ease: 'none',
        scrollTrigger: { trigger: text, start: 'top 78%', end: 'bottom 50%', scrub: 0.3 }
      });
    });

    ScrollTrigger.refresh();
  });
}());
